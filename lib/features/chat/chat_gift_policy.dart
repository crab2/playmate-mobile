import 'dart:convert';

import '../../core/api/json_codec.dart';
import '../orders/room_models.dart';

const String noRoomGiftRecipientsMessage = '当前房间暂无可接收礼物的成员';
const int maxRoomGiftRecipients = 100;
const int maxGiftQuantity = 2147483647;
const int maxSafeGiftTotalFace = 9007199254740991;

class RoomGiftRecipient {
  const RoomGiftRecipient({
    required this.userId,
    required this.name,
    this.avatarUrl = '',
  });

  final String userId;
  final String name;
  final String avatarUrl;
}

class RoomGiftReceiptRecipient {
  const RoomGiftReceiptRecipient({
    required this.userId,
    required this.name,
    required this.transactionId,
    this.avatarUrl = '',
  });

  final String userId;
  final String name;
  final String transactionId;
  final String avatarUrl;
}

class RoomGiftReceipt {
  const RoomGiftReceipt({
    required this.skuId,
    required this.giftName,
    required this.giftIcon,
    required this.quantity,
    required this.totalFace,
    required this.recipients,
  });

  final String skuId;
  final String giftName;
  final String giftIcon;
  final int quantity;
  final int totalFace;
  final List<RoomGiftReceiptRecipient> recipients;
}

class PendingRoomGiftCommand {
  const PendingRoomGiftCommand({
    required this.chatRoomId,
    required this.receiverUserIds,
    required this.skuId,
    required this.quantity,
    required this.idempotencyKey,
    required this.expectedTotalFace,
    this.ackConfirmed = true,
  });

  final String chatRoomId;
  final List<String> receiverUserIds;
  final String skuId;
  final int quantity;
  final String idempotencyKey;
  final int expectedTotalFace;
  final bool ackConfirmed;

  Map<String, dynamic> toJson() => {
    'chatRoomId': chatRoomId,
    'receiverUserIds': receiverUserIds,
    'skuId': skuId,
    'quantity': quantity,
    'idempotencyKey': idempotencyKey,
    'ackConfirmed': ackConfirmed,
    'expectedTotalFace': expectedTotalFace,
  };
}

bool isGiftBalanceInsufficientCode(Object? code) =>
    code?.toString() == '1002034013';

/// 数量与单人小计校验，与 PC 客户端 `giftQuantity` 一致。
({int quantity, bool valid, int? total}) parseGiftQuantity(
  String raw,
  int unitFace,
) {
  if (!RegExp(r'^\d+$').hasMatch(raw)) {
    return (quantity: 0, valid: false, total: null);
  }
  final quantity = int.tryParse(raw);
  if (quantity == null ||
      quantity <= 0 ||
      quantity > maxGiftQuantity ||
      unitFace <= 0) {
    return (quantity: 0, valid: false, total: null);
  }
  if (quantity > maxSafeGiftTotalFace ~/ unitFace) {
    return (quantity: quantity, valid: false, total: null);
  }
  final total = unitFace * quantity;
  return (quantity: quantity, valid: true, total: total);
}

/// 房间多收礼人总价校验，与 PC 客户端 `roomGiftTotal` 一致。
int? computeRoomGiftTotal(int? perPersonTotal, int recipientCount) {
  if (perPersonTotal == null ||
      perPersonTotal <= 0 ||
      recipientCount < 1 ||
      recipientCount > maxRoomGiftRecipients) {
    return null;
  }
  if (perPersonTotal > maxSafeGiftTotalFace ~/ recipientCount) return null;
  return perPersonTotal * recipientCount;
}

/// 解析公屏礼物消息 JSON（`messageType == 9`），与 PC 客户端 `parseRoomGiftReceipt` 一致。
RoomGiftReceipt? parseRoomGiftReceipt(String content) {
  if (content.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(content);
    if (decoded is! Map) return null;
    final json = asJsonMap(decoded);
    if (asString(json['type']) != 'GIFT') return null;
    final skuId = asId(json['skuId']);
    final giftName = asString(json['giftName']);
    final quantity = _readPositiveInt(json['quantity']);
    final totalFace = _readPositiveInt(json['totalFace']);
    final rawRecipients = json['recipients'];
    if (skuId.isEmpty ||
        giftName.isEmpty ||
        quantity == null ||
        totalFace == null ||
        rawRecipients is! List ||
        rawRecipients.isEmpty ||
        rawRecipients.length > maxRoomGiftRecipients) {
      return null;
    }
    final recipients = <RoomGiftReceiptRecipient>[];
    for (final row in rawRecipients) {
      if (row is! Map) return null;
      final map = asJsonMap(row);
      final userId = asId(map['userId']);
      final transactionId = asId(map['transactionId']);
      if (userId.isEmpty ||
          transactionId.isEmpty ||
          map['name'] is! String) {
        return null;
      }
      recipients.add(
        RoomGiftReceiptRecipient(
          userId: userId,
          name: map['name'] as String,
          transactionId: transactionId,
          avatarUrl: asString(map['avatarUrl']),
        ),
      );
    }
    return RoomGiftReceipt(
      skuId: skuId,
      giftName: giftName,
      giftIcon: json['giftIcon'] is String ? json['giftIcon'] as String : '',
      quantity: quantity,
      totalFace: totalFace,
      recipients: recipients,
    );
  } on FormatException {
    return null;
  }
}

int? _readPositiveInt(dynamic raw) {
  if (raw is int && raw >= 1) return raw;
  if (raw is num && raw >= 1 && raw == raw.truncateToDouble()) {
    return raw.toInt();
  }
  return null;
}

String formatGroupedInt(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return negative ? '-$buffer' : buffer.toString();
}

/// 决定聊天输入栏是否展示「送礼物」入口：
/// - 客服会话隐藏（与 PC 一致）
/// - 多人群聊（试音房、订单履约房、群聊、超过 2 名在房成员）不展示送礼物入口
/// - 仅一对一陪玩私聊展示送礼物入口
bool shouldShowChatGiftEntry({
  required OrderRoomSnapshot? room,
  required bool isSupportChat,
}) {
  if (isSupportChat || room == null) return false;
  if (room.isSupportRoom) return false;
  if (!room.isOneOnOneChatRoom) return false;
  if (room.members.any((member) => member.userType == 1 || member.role == '客服')) {
    return false;
  }
  final activeMembers = room.members.where((member) => member.inRoom).length;
  if (activeMembers > 2) return false;
  return true;
}
