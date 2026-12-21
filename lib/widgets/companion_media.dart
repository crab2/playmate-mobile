import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'origin_ui.dart';

Future<void> playCompanionIntro(
  BuildContext context,
  String source, {
  bool video = false,
}) async {
  final uri = Uri.tryParse(source);
  if (uri == null ||
      !{'http', 'https'}.contains(uri.scheme) ||
      uri.host.isEmpty) {
    showOriginMessage(context, '介绍媒体地址不可用');
    return;
  }
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux)) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (context.mounted) showOriginMessage(context, '暂时无法播放，请稍后重试');
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _IntroPlayer(uri: uri, video: video),
  );
}

class _IntroPlayer extends StatefulWidget {
  const _IntroPlayer({required this.uri, required this.video});
  final Uri uri;
  final bool video;
  @override
  State<_IntroPlayer> createState() => _IntroPlayerState();
}

class _IntroPlayerState extends State<_IntroPlayer> {
  late final controller = VideoPlayerController.networkUrl(widget.uri);
  String? error;
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await controller.initialize();
      if (mounted) await controller.play();
    } catch (_) {
      if (mounted) setState(() => error = '暂时无法播放，请稍后重试');
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.video ? '视频介绍' : '语音介绍',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (error != null || value.hasError)
              const Text('暂时无法播放，请稍后重试')
            else if (!value.isInitialized)
              const LinearProgressIndicator()
            else ...[
              if (widget.video)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .55,
                  ),
                  child: AspectRatio(
                    aspectRatio: value.aspectRatio,
                    child: VideoPlayer(controller),
                  ),
                ),
              Row(
                children: [
                  IconButton(
                    tooltip: value.isPlaying ? '暂停' : '播放',
                    icon: Icon(
                      value.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                    onPressed: () async {
                      if (value.isPlaying) {
                        await controller.pause();
                      } else {
                        if (value.isCompleted) {
                          await controller.seekTo(Duration.zero);
                        }
                        await controller.play();
                      }
                    },
                  ),
                  Expanded(
                    child: VideoProgressIndicator(
                      controller,
                      allowScrubbing: true,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                  Text(
                    '${value.position.inSeconds}s / ${value.duration.inSeconds}s',
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

Future<void> viewCompanionGallery(
  BuildContext context,
  List<String> photos,
  int index,
) async {
  final controller = PageController(initialPage: index);
  await showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          PageView(
            controller: controller,
            children: [
              for (final photo in photos)
                InteractiveViewer(
                  child: Center(
                    child: OriginMedia(
                      url: photo,
                      asset: '',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
            ],
          ),
          SafeArea(
            child: BackButton(
              color: Colors.white,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
}
