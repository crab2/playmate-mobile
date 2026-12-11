import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import '../../core/api/json_codec.dart';

bool get usesAppleRecharge =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

typedef AppleRechargeSession = ({String memberId, int generation});

const _invalidResponse = ApiError(
  '暂时无法核实 App Store 充值，请重试',
  kind: ApiErrorKind.protocol,
);
const _sessionChanged = ApiError(
  '登录状态已变化，请重新登录',
  kind: ApiErrorKind.unauthorized,
);
const _sixYuanFen = 600;

typedef _AppleRechargeQuote = ({
  String productId,
  int diamondAmount,
  int commissionBasisPoints,
  String fundName,
});

class AppleRechargeProduct {
  const AppleRechargeProduct._(this._quote, this.displayPrice);

  final _AppleRechargeQuote _quote;
  final String displayPrice;

  int get diamondAmount => _quote.diamondAmount;
  String get fundName => _quote.fundName;
}

class AppleRechargeCredit {
  const AppleRechargeCredit._(
    this.rechargeOrderNo,
    this.diamondAmount,
    this.fundName,
  );

  final String rechargeOrderNo;
  final int diamondAmount;
  final String fundName;
}

enum ApplePurchaseStatus { purchased, pending, cancelled }

class AppleRecharge extends ChangeNotifier {
  AppleRecharge(this._api, this._currentSession, this._refreshWallet) {
    _channel.setMethodCallHandler(_handleStoreEvent);
  }

  static const _channel = MethodChannel('origin.apple_recharge');
  static const _path = '/client/payment/recharge/apple';
  static const _skipRecovery = {1013020010, 1013020011};
  static const quoteChanged = 'APPLE_RECHARGE_QUOTE_CHANGED';

  final ApiClient _api;
  final AppleRechargeSession? Function() _currentSession;
  final Future<void> Function() _refreshWallet;
  final _confirming = <(AppleRechargeSession, String), Future<void>>{};
  Future<void>? _recovery;
  bool _recoverAgain = false;
  bool _disposed = false;
  bool _purchasing = false;
  (AppleRechargeSession, AppleRechargeCredit)? _lastCredit;

  AppleRechargeCredit? get lastCredit {
    final entry = _lastCredit;
    return entry?.$1 == _currentSession() ? entry?.$2 : null;
  }

  Future<AppleRechargeProduct> loadProduct() async {
    final session = _currentSession() ?? (throw _sessionChanged);
    final json = await _api.get<dynamic>('$_path/product');
    _requireSession(session);
    final quote = _decodeQuote(asJsonMap(json));
    final displayPrice = await _store('product', {
      'productId': quote.productId,
    });
    _requireSession(session);
    if (displayPrice is! String || displayPrice.isEmpty) throw _invalidResponse;
    return AppleRechargeProduct._(quote, displayPrice);
  }

  Future<ApplePurchaseStatus> purchase(AppleRechargeProduct product) async {
    if (_purchasing) {
      throw const ApiError(
        '已有一笔 App Store 充值正在处理',
        kind: ApiErrorKind.business,
      );
    }
    final session = _currentSession() ?? (throw _sessionChanged);
    _purchasing = true;
    _lastCredit = null;
    notifyListeners();
    try {
      await recover();
      _requireSession(session);
      // Resolving an earlier payment should not open another Apple payment sheet.
      if (lastCredit != null) return ApplePurchaseStatus.purchased;
      final prepare = asJsonMap(await _api.post<dynamic>('$_path/prepare'));
      _requireSession(session);
      final quote = _decodeQuote(prepare);
      if (quote != product._quote) {
        throw const ApiError(
          '充值档已更新，请重新加载后确认',
          kind: ApiErrorKind.business,
          code: quoteChanged,
        );
      }
      final token = asString(prepare['appAccountToken']);
      if (token.isEmpty) throw _invalidResponse;
      final result = asJsonMap(
        await _store('purchase', {
          'productId': quote.productId,
          'appAccountToken': token,
        }),
      );
      _requireSession(session);
      switch (result['status']) {
        case 'pending':
          return ApplePurchaseStatus.pending;
        case 'cancelled':
          return ApplePurchaseStatus.cancelled;
        case 'purchased':
          await _confirm(session, asJsonMap(result['receipt']));
          return ApplePurchaseStatus.purchased;
        default:
          throw _invalidResponse;
      }
    } finally {
      _purchasing = false;
    }
  }

  Future<void> recover() {
    if (_disposed) return Future.value();
    final session = _currentSession();
    if (session == null) return Future.value();
    final active = _recovery;
    if (active != null) return active;
    return _recovery = _recover(session).whenComplete(() {
      _recovery = null;
      if (_recoverAgain) {
        _recoverAgain = false;
        recoverQuietly();
      }
    });
  }

  void recoverQuietly() {
    if (_disposed) return;
    if (_recovery != null) {
      _recoverAgain = true;
      return;
    }
    unawaited(recover().onError<ApiError>((_, _) {}));
  }

  Future<void> _recover(AppleRechargeSession session) async {
    final receipts = await _store('unfinished');
    _requireSession(session);
    if (receipts is! List) throw _invalidResponse;
    ApiError? failed;
    for (final receipt in receipts) {
      _requireSession(session);
      try {
        await _confirm(session, asJsonMap(receipt));
      } on ApiError catch (error) {
        if (!_skipRecovery.contains(error.code)) failed ??= error;
      }
    }
    if (failed != null) throw failed;
  }

  Future<void> _confirm(
    AppleRechargeSession session,
    Map<String, dynamic> receipt,
  ) async {
    final id = asString(receipt['transactionId']);
    final signedTransaction = asString(receipt['signedTransaction']);
    if (id.isEmpty || signedTransaction.isEmpty) throw _invalidResponse;
    final key = (session, id);
    await _confirming.putIfAbsent(
      key,
      () => _credit(session, id, signedTransaction).whenComplete(() {
        _confirming.remove(key);
      }),
    );
  }

  Future<void> _credit(
    AppleRechargeSession session,
    String id,
    String signedTransaction,
  ) async {
    _requireSession(session);
    final json = asJsonMap(
      await _api.post<dynamic>(
        '$_path/confirm',
        body: {'signedTransaction': signedTransaction},
      ),
    );
    final amount = readFundAmount(json['amountFen']);
    final diamonds = readFundAmount(json['diamondAmount']);
    final orderNo = asString(json['rechargeOrderNo']);
    final fundName = asString(json['fundName']);
    if (amount != _sixYuanFen ||
        diamonds == null ||
        diamonds <= 0 ||
        orderNo.isEmpty ||
        fundName.isEmpty) {
      throw _invalidResponse;
    }
    // Apple may redeliver this receipt until the server has credited the wallet.
    try {
      await _store('finish', {'transactionId': id});
    } finally {
      if (!_disposed && _currentSession() == session) {
        _lastCredit = (
          session,
          AppleRechargeCredit._(orderNo, diamonds, fundName),
        );
        notifyListeners();
        unawaited(_refreshWallet());
      }
    }
  }

  static _AppleRechargeQuote _decodeQuote(Map<String, dynamic> json) {
    final productId = asString(json['productId']);
    final amountFen = readFundAmount(json['amountFen']);
    final diamonds = readFundAmount(json['diamondAmount']);
    final commission = readFundAmount(json['commissionBasisPoints']);
    final fundName = asString(json['fundName']);
    if (productId.isEmpty ||
        amountFen != _sixYuanFen ||
        diamonds == null ||
        diamonds <= 0 ||
        commission == null ||
        commission < 0 ||
        commission >= 10000 ||
        fundName.isEmpty) {
      throw _invalidResponse;
    }
    return (
      productId: productId,
      diamondAmount: diamonds,
      commissionBasisPoints: commission,
      fundName: fundName,
    );
  }

  Future<Object?> _handleStoreEvent(MethodCall call) async {
    if (call.method == 'transactionUpdated') recoverQuietly();
    return null;
  }

  static Future<Object?> _store(
    String method, [
    Map<String, Object>? args,
  ]) async {
    try {
      return await _channel.invokeMethod<Object?>(method, args);
    } on PlatformException catch (error) {
      throw ApiError(
        error.message ?? 'App Store 充值暂不可用',
        kind: ApiErrorKind.business,
        code: error.code,
      );
    } on MissingPluginException {
      throw const ApiError(
        'App Store 充值暂不可用',
        kind: ApiErrorKind.configuration,
      );
    }
  }

  void _requireSession(AppleRechargeSession expected) {
    if (_disposed || _currentSession() != expected) throw _sessionChanged;
  }

  @override
  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    super.dispose();
  }
}
