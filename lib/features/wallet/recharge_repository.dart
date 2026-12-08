import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/api/fund_amount.dart';
import '../../core/api/json_codec.dart';
import '../../core/config/app_config.dart';

const previousRechargePending = 1002029006;
const rechargeRealnameRequired = 1002090001;

// Core rejects these before creating a new payment attempt.
const rechargeInputRejected = {1002029000, 1002029005};

enum RechargeWallet {
  wechat('WECHAT', '微信支付'),
  alipay('ALIPAY', '支付宝'),
  unionPay('UQRCODEPAY', '云闪付');

  const RechargeWallet(this.code, this.label);

  final String code;
  final String label;

  static RechargeWallet? fromCode(dynamic code) {
    for (final wallet in values) {
      if (wallet.code == code) return wallet;
    }
    return null;
  }
}

int? parseRechargeFen(String text) {
  final match = RegExp(r'^(\d{1,7})(?:\.(\d{1,2}))?$').firstMatch(text.trim());
  if (match == null) return null;
  final fen =
      int.parse(match[1]!) * 100 + int.parse((match[2] ?? '').padRight(2, '0'));
  return fen >= 1 && fen <= 100000000 ? fen : null;
}

String formatRechargeFen(int fen) =>
    '${fen ~/ 100}.${(fen % 100).toString().padLeft(2, '0')}';

sealed class RechargeRecovery {
  const RechargeRecovery();
}

class RechargeRequest extends RechargeRecovery {
  const RechargeRequest(this.requestNo, this.amountFen, this.wallet);

  final String requestNo;
  final int amountFen;
  final RechargeWallet wallet;
}

class RechargeAttempt extends RechargeRecovery {
  const RechargeAttempt(this.id);

  final String id;
}

enum RechargeStatus {
  pending('待支付'),
  unknown('支付结果确认中'),
  prepared('充值单待提交'),
  manualReview('付款结果待核对'),
  paid('充值成功'),
  failed('支付失败'),
  closed('充值单已关闭'),
  refunded('充值已退款'),
  partiallyRefunded('充值已部分退款');

  const RechargeStatus(this.label);

  final String label;

  bool get isTerminal => switch (this) {
    paid || failed || closed || refunded || partiallyRefunded => true,
    _ => false,
  };

  static RechargeStatus fromJson(Map<String, dynamic> json) {
    final refund = asString(json['refundState']);
    if (refund == 'PARTIAL') return partiallyRefunded;
    if (refund == 'FULL' || json['status'] == 'REFUNDED') return refunded;

    final state = asString(json['paymentState']);
    final attempt = asString(json['attemptStatus']);
    if (state == 'MANUAL_REVIEW' || attempt == 'MANUAL_REVIEW') {
      return manualReview;
    }
    if (state == 'PREPARED' || attempt == 'PREPARED') return prepared;
    return switch (state.isNotEmpty ? state : asString(json['status'])) {
      'PAID' || 'SUCCESS' => paid,
      'CLOSED' || 'EXPIRED' || 'CANCELLED' => closed,
      'FAILED' => failed,
      'PENDING_PAYMENT' => pending,
      'MANUAL_REVIEW' => manualReview,
      'PREPARED' => prepared,
      'REFUNDED' => refunded,
      'PARTIALLY_REFUNDED' => partiallyRefunded,
      '' => switch (asString(json['payStatus'])) {
        '0' || '1' => pending,
        '2' => paid,
        '3' => failed,
        '5' => closed,
        _ => unknown,
      },
      _ => unknown,
    };
  }
}

class RechargeOrder {
  RechargeOrder._(Map<String, dynamic> json, this.attemptId)
    : orderNo = asString(json['rechargeOrderNo']),
      wallet = RechargeWallet.fromCode(json['accountType']),
      status = RechargeStatus.fromJson(json),
      statusMessage = asString(json['statusMessage']),
      amountFen = parseRechargeFen(asString(json['payAmountCny'])),
      arrival = readFundAmount(json['arrivalFundAmount']),
      fundName = asString(json['fundName']),
      deadline = _deadline(json),
      _channel = asString(json['paymentChannel']),
      _cashierContent = asString(json['qrCodeContent']);

  final String attemptId;
  final String orderNo;
  final RechargeWallet? wallet;
  final RechargeStatus status;
  final String statusMessage;
  final int? amountFen;
  final int? arrival;
  final String fundName;
  final DateTime? deadline;
  final String _channel;
  final String _cashierContent;

  static const _cashierHosts = {'pay.wsmsd.cn', 'pay.lakala.com'};
  static final _invalidUrlCharacters = RegExp(r'[\s\\]');
  static final _legacyDeadline = RegExp(r'^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d$');

  static DateTime? _deadline(Map<String, dynamic> json) {
    final iso = asString(json['paymentDeadline']);
    if (iso.isNotEmpty) return DateTime.tryParse(iso);
    final legacy = asString(json['orderExpireTime']);
    // Older Core responses use the server's time zone (Asia/Shanghai).
    if (_legacyDeadline.hasMatch(legacy)) {
      return DateTime.tryParse('${legacy.replaceFirst(' ', 'T')}+08:00');
    }
    return null;
  }

  Uri? cashierUri(DateTime now) {
    if (status != RechargeStatus.pending ||
        _channel != 'LAKALA_CASHIER' ||
        deadline?.isAfter(now) != true ||
        _cashierContent.length > 8192 ||
        _invalidUrlCharacters.hasMatch(_cashierContent)) {
      return null;
    }
    final uri = Uri.tryParse(_cashierContent);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.authority.contains('@') ||
        uri.port != 443 ||
        !_cashierHosts.contains(uri.host)) {
      return null;
    }
    return uri;
  }
}

class RechargeRepository {
  RechargeRepository(this._api, this._config);

  final ApiClient _api;
  final AppConfig _config;

  static const _path = '/client/payment/recharge';
  static final _id = RegExp(r'^[1-9]\d{0,18}$');
  static const _protocolError = ApiError(
    '未能核实充值单，请重试查询',
    kind: ApiErrorKind.protocol,
  );

  Future<RechargeOrder> create(RechargeRequest request) async {
    final order = _decode(
      await _api.post<dynamic>(
        '$_path/create',
        body: {
          'purchaseType': 1,
          'payAmountCny': request.amountFen / 100,
          'accountType': request.wallet.code,
          'requestNo': request.requestNo,
        },
      ),
    );
    if (order.amountFen != request.amountFen ||
        order.wallet != request.wallet) {
      throw _protocolError;
    }
    return order;
  }

  Future<RechargeOrder?> latestPending() async {
    final json = await _api.get<dynamic>('$_path/pending/latest');
    return json == null ? null : _decode(json);
  }

  Future<RechargeOrder> get(String attemptId) async => _decode(
    await _api.get<dynamic>(
      '$_path/get',
      query: {'paymentAttemptId': attemptId},
    ),
    expectedId: attemptId,
  );

  Future<RechargeOrder> cancel(String attemptId) async => _decode(
    await _api.post<dynamic>(
      '$_path/cancel',
      body: {'paymentAttemptId': attemptId},
    ),
    expectedId: attemptId,
  );

  RechargeOrder _decode(dynamic response, {String? expectedId}) {
    final json = asJsonMap(response);
    final id = asId(json['paymentAttemptId']);
    if (!_id.hasMatch(id) || expectedId != null && id != expectedId) {
      throw _protocolError;
    }
    return RechargeOrder._(json, id);
  }

  String _recoveryKey(String memberId) =>
      'origin.recharge.${Uri.encodeComponent(jsonEncode([_config.resolve('').toString(), _config.tenantCode, memberId]))}';

  // Save only what is needed to resolve the original attempt after app restart.
  Future<RechargeRecovery?> readRecovery(String memberId) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_recoveryKey(memberId));
    if (value == null) return null;
    try {
      final json = asJsonMap(jsonDecode(value));
      final attemptId = asId(json['attemptId']);
      if (_id.hasMatch(attemptId)) return RechargeAttempt(attemptId);
      final requestNo = asString(json['requestNo']);
      final amountFen = json['amountFen'];
      final wallet = RechargeWallet.fromCode(json['accountType']);
      if (requestNo.isNotEmpty &&
          requestNo.length <= 64 &&
          amountFen is int &&
          amountFen >= 1 &&
          amountFen <= 100000000 &&
          wallet != null) {
        return RechargeRequest(requestNo, amountFen, wallet);
      }
    } on FormatException {
      // Recover from an unreadable local entry through the server's pending query.
    }
    return null;
  }

  Future<void> saveRecovery(String memberId, RechargeRecovery? recovery) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _recoveryKey(memberId);
    final saved = switch (recovery) {
      RechargeAttempt(:final id) => await prefs.setString(
        key,
        jsonEncode({'attemptId': id}),
      ),
      RechargeRequest(:final requestNo, :final amountFen, :final wallet) =>
        await prefs.setString(
          key,
          jsonEncode({
            'requestNo': requestNo,
            'amountFen': amountFen,
            'accountType': wallet.code,
          }),
        ),
      null => await prefs.remove(key),
    };
    if (!saved) {
      throw const ApiError('无法保存充值记录，请重试', kind: ApiErrorKind.configuration);
    }
  }
}
