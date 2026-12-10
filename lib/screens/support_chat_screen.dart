import 'room_text_chat_screen.dart';

class SupportChatScreen extends RoomTextChatScreen {
  const SupportChatScreen({
    super.key,
    required String roomId,
    required super.owner,
    super.initialRoom,
    super.initialDraft = '',
  }) : super(roomId: roomId, isSupportChat: true);
}
