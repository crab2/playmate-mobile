import 'dart:convert';

import '../orders/room_models.dart';
import 'chat_attachment_models.dart';
import 'chat_gift_policy.dart';

/// 展示层参与者称呼，客服统一展示为「客服（昵称）」，与 PC 客户端一致。
String conversationParticipantName(
  String? name, {
  int? userType,
  String? role,
}) {
  final nickname = (name ?? '').trim().isEmpty ? '房间成员' : name!.trim();
  if (userType != 1 && role != '客服') return nickname;
  final match = RegExp(r'^客服[（(](.*)[）)]$').firstMatch(nickname);
  final inner = match != null ? match.group(1)!.trim() : nickname;
  return '客服（${inner.isEmpty ? '专员' : inner}）';
}

/// 私聊中查找对方成员（优先客服或非当前用户 ID 的成员）。
OrderRoomMember? conversationCounterpart(
  OrderRoomSnapshot room,
  String currentUserId,
) {
  if (!room.isPrivateConversation) return null;
  final inRoomMembers = room.members.where((m) => m.inRoom).toList();
  final pool = inRoomMembers.isNotEmpty ? inRoomMembers : room.members;
  for (final member in pool) {
    if (member.userType == 1 || member.role == '客服') return member;
    if (currentUserId.isEmpty || member.userId != currentUserId) {
      return member;
    }
  }
  return null;
}

/// 统一会话标题：私聊展示对端昵称，历史房展示历史名，群聊展示房间名。
String conversationDisplayTitle(
  OrderRoomSnapshot room,
  String currentUserId,
) {
  if (room.isHistoryOnly) {
    return room.name.endsWith(' - 历史会话') ? room.name : '历史会话';
  }
  if (!room.isPrivateConversation) {
    return room.name.trim().isEmpty ? '群聊会话' : room.name.trim();
  }
  final counterpart = conversationCounterpart(room, currentUserId);
  if (counterpart != null) {
    return conversationParticipantName(
      counterpart.name,
      userType: counterpart.userType,
      role: counterpart.role,
    );
  }
  final cleaned = room.name
      .replaceFirst(
        RegExp(r'\s*[·・]\s*一对一(?:客服沟通|咨询|沟通|语音沟通|售前接待)?\s*$'),
        '',
      )
      .trim();
  if (cleaned.isNotEmpty) return cleaned;
  return room.isSupportRoom ? '在线客服' : '私聊会话';
}

/// 会话类型标签，用于列表角标和详情页副标题。
String conversationTypeLabel(OrderRoomSnapshot room) {
  if (room.isHistoryOnly) return '历史记录';
  if (room.isSupportRoom) return '客服';
  if (room.isPrivateConversation) return '私聊';
  if (room.isAuditionRoom) return '语音找人';
  if (room.isOrderFulfillmentRoom) return '订单群';
  if (room.roomType.toUpperCase() == 'PARTY') return '派对群';
  return '群聊';
}

/// 短订单号标签，与 PC 客户端 `conversationDirectory.ts` 一致。
String? conversationOrderShortLabel(String orderNo) {
  final trimmed = orderNo.trim();
  if (trimmed.isEmpty) return null;
  final match = RegExp(r'(\d{4})(\d{2})(\d{2})-(\d+)$').firstMatch(trimmed);
  if (match != null) {
    return '${match.group(2)}/${match.group(3)} #${match.group(4)}';
  }
  return trimmed.length > 8
      ? '#${trimmed.substring(trimmed.length - 8)}'
      : '#$trimmed';
}

/// 会话列表摘要清洗：把结构化 JSON 卡片转为可读摘要，普通文本原样返回。
String conversationMessagePreview(String? rawContent, {int? messageType}) {
  if (messageType == 8) return '[服务评价]';
  if (messageType == 2) return '[服务推荐]';
  if (messageType == 3) return '[语音介绍]';
  if (messageType == 10) return '[下单咨询]';
  if (messageType == 11) return '[咨询卡片]';
  final value = (rawContent ?? '').trim();
  if (value.isEmpty) {
    return switch (messageType) {
      4 => '[图片]',
      5 => '[文件]',
      6 => '[视频]',
      9 => '[礼物]',
      _ => '',
    };
  }
  if (RegExp(r'^\s*\{\s*"type"\s*:\s*"EVALUATION_INVITE"\s*[,}]').hasMatch(value)) {
    return '[服务评价]';
  }
  if (messageType == 4 || messageType == 5 || messageType == 6) {
    final attachment = parseChatAttachmentContent(value);
    if (attachment != null) {
      if (messageType == 4) return attachment.isSticker ? '[表情]' : '[图片]';
      if (messageType == 5) {
        return attachment.fileName.isNotEmpty
            ? '[文件] ${attachment.fileName}'
            : '[文件]';
      }
      return '[视频]';
    }
  }
  if (messageType == 9) {
    final gift = parseRoomGiftReceipt(value);
    return gift != null ? '[礼物] ${gift.giftName}' : '[礼物]';
  }
  if (value.startsWith('{')) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) {
        final type = decoded['type']?.toString().trim() ?? '';
        switch (type) {
          case 'EVALUATION_INVITE':
            return '[服务评价]';
          case 'GIFT':
            final giftName = decoded['giftName']?.toString().trim() ?? '';
            return giftName.isNotEmpty ? '[礼物] $giftName' : '[礼物]';
          case 'service_recommend':
            final name = decoded['displayName']?.toString().trim() ?? '';
            return name.isNotEmpty ? '[推荐服务] $name' : '[推荐服务]';
          case 'AUDIO_INTRO':
            return '[语音介绍]';
          case 'CONSULTATION_CARD':
            final title = decoded['title']?.toString().trim() ?? '';
            return title.isNotEmpty ? '[咨询] $title' : '[咨询卡片]';
          case 'CUSTOM_ORDER_CARD':
            final title = decoded['displayName']?.toString().trim() ?? '';
            return title.isNotEmpty ? '[下单咨询] $title' : '[下单咨询]';
        }
        if (decoded.containsKey('stickerId')) return '[表情]';
        if (decoded.containsKey('fileId') && decoded.containsKey('mimeType')) {
          final mime = decoded['mimeType']?.toString().toLowerCase() ?? '';
          if (mime.startsWith('image/')) return '[图片]';
          if (mime.startsWith('video/')) return '[视频]';
          final fileName = decoded['fileName']?.toString().trim() ?? '';
          return fileName.isNotEmpty ? '[文件] $fileName' : '[文件]';
        }
      }
    } on FormatException {
      // 普通文本保持原样。
    }
  }
  return value.replaceAll(RegExp(r'\s+'), ' ');
}

DateTime? parseConversationDateTime(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) return null;
  final normalized = text.contains('T') ? text : text.replaceFirst(' ', 'T');
  return DateTime.tryParse(normalized)?.toLocal();
}

/// 微信式会话时间：今天 HH:mm，昨天「昨天」，近 7 天星期几，同年 M 月 D 日，跨年 YYYY 年 M 月 D 日。
String formatConversationListTime(String? raw, {DateTime? now}) {
  final target = parseConversationDateTime(raw);
  if (target == null) return '';
  final current = now ?? DateTime.now();
  final sameDay = target.year == current.year &&
      target.month == current.month &&
      target.day == current.day;
  if (sameDay) {
    final hh = target.hour.toString().padLeft(2, '0');
    final mm = target.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
  final targetDate = DateTime.utc(target.year, target.month, target.day);
  final currentDate = DateTime.utc(current.year, current.month, current.day);
  final diffDays = currentDate.difference(targetDate).inDays;
  if (diffDays == 1) return '昨天';
  if (diffDays > 1 && diffDays < 7) {
    const weekdays = [
      '星期一',
      '星期二',
      '星期三',
      '星期四',
      '星期五',
      '星期六',
      '星期日',
    ];
    return weekdays[target.weekday - 1];
  }
  if (target.year == current.year) {
    return '${target.month} 月 ${target.day} 日';
  }
  return '${target.year} 年 ${target.month} 月 ${target.day} 日';
}

/// 聊天气泡与历史查找时间展示。
String formatChatMessageTime(String? raw, {DateTime? now}) {
  final target = parseConversationDateTime(raw);
  if (target == null) return '';
  final current = now ?? DateTime.now();
  final hh = target.hour.toString().padLeft(2, '0');
  final mm = target.minute.toString().padLeft(2, '0');
  final sameDay = target.year == current.year &&
      target.month == current.month &&
      target.day == current.day;
  if (sameDay) return '$hh:$mm';
  final month = target.month.toString().padLeft(2, '0');
  final day = target.day.toString().padLeft(2, '0');
  if (target.year == current.year) return '$month-$day $hh:$mm';
  return '${target.year}-$month-$day $hh:$mm';
}

int _compareRoomIdDesc(String left, String right) {
  final a = BigInt.tryParse(left.trim());
  final b = BigInt.tryParse(right.trim());
  if (a != null && b != null) return b.compareTo(a);
  return right.compareTo(left);
}

/// 按最后通信时间倒序稳定排列，同时间按房间 ID 倒序（与 PC `sortRoomsByLastCommunication` 一致）。
List<OrderRoomSnapshot> sortRoomsByLastCommunication(
  List<OrderRoomSnapshot> rooms,
) {
  final indexed = rooms.indexed.toList();
  indexed.sort((left, right) {
    final leftEpoch =
        parseConversationDateTime(left.$2.lastCommunicationTime)
            ?.millisecondsSinceEpoch ??
        0;
    final rightEpoch =
        parseConversationDateTime(right.$2.lastCommunicationTime)
            ?.millisecondsSinceEpoch ??
        0;
    if (leftEpoch != rightEpoch) return rightEpoch.compareTo(leftEpoch);
    if (left.$2.lastCommunicationTime.isNotEmpty &&
        right.$2.lastCommunicationTime.isNotEmpty) {
      return _compareRoomIdDesc(left.$2.id, right.$2.id);
    }
    return left.$1.compareTo(right.$1);
  });
  return [for (final entry in indexed) entry.$2];
}
