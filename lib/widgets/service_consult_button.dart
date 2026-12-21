import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/app_state.dart';
import '../screens/identity_screen.dart';
import '../core/theme.dart';
import '../screens/auth_gate.dart';
import '../screens/support_chat_screen.dart';
import 'origin_ui.dart';
import 'twitch_discovery_ui.dart';

/// Scene 1 asks about a product. Scene 3 hands the current specification and
/// requirement draft to reception. The server resolves the active reception.
class ServiceConsultButton extends StatefulWidget {
  const ServiceConsultButton({
    super.key,
    required this.intent,
    this.label = '咨询',
    this.enabled = true,
    this.compact = false,
    this.outlined = false,
  });
  final Map<String, dynamic> intent;
  final String label;
  final bool enabled;
  final bool compact;
  final bool outlined;
  @override
  State<ServiceConsultButton> createState() => _ServiceConsultButtonState();
}

class _ServiceConsultButtonState extends State<ServiceConsultButton> {
  bool busy = false;
  String? signature, requestNo;
  Object? requestOwner;

  Future<void> _open() async {
    if (busy) return;
    setState(() => busy = true);
    final state = ClubScope.of(context);
    try {
      if (!await ensureSignedIn(context) || !mounted) return;
      final owner = state.currentUser;
      final intent = Map.of(widget.intent);
      final key = jsonEncode(intent);
      if (signature != key || owner != requestOwner) {
        signature = key;
        requestOwner = owner;
        requestNo = const Uuid().v4();
      }
      if (state.isLive && !state.realNameVerified) {
        await showIdentityPrompt(context);
        return;
      }
      final room =
          await state.reception?.consultService(
            context: intent,
            requestNo: requestNo!,
          ) ??
          'demo';
      if (!mounted ||
          owner != state.currentUser ||
          ModalRoute.of(context)?.isCurrent != true ||
          !TickerMode.of(context)) {
        return;
      }
      signature = null;
      await pushScreen(context, SupportChatScreen(roomId: room, owner: owner));
    } catch (error) {
      if (mounted &&
          requestOwner == state.currentUser &&
          ModalRoute.of(context)?.isCurrent == true &&
          TickerMode.of(context)) {
        showOriginMessage(context, '$error');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final disabled = busy || !widget.enabled;
    final labelText = busy ? '正在接入…' : widget.label;
    if (widget.outlined) {
      return OutlinedButton(
        onPressed: disabled ? null : _open,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 36),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          backgroundColor: TwitchDiscoveryColors.pillBg,
          foregroundColor: OriginColors.text,
          side: const BorderSide(color: OriginColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.headset_mic_rounded, size: 13.5),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                labelText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }
    return TextButton.icon(
      onPressed: disabled ? null : _open,
      style: widget.compact
          ? TextButton.styleFrom(
              minimumSize: const Size(44, 34),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: OriginColors.text,
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            )
          : TextButton.styleFrom(
              foregroundColor: OriginColors.text,
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
      icon: Icon(
        Icons.headset_mic_rounded,
        size: widget.compact ? 15 : 17,
        color: OriginColors.info,
      ),
      label: Text(labelText),
    );
  }
}
