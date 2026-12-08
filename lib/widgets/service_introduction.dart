import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'origin_ui.dart';

class ServicePhoto extends StatelessWidget {
  const ServicePhoto({
    super.key,
    required this.url,
    required this.label,
    this.height,
  });
  final String url, label;
  final double? height;
  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'http', 'https'}.contains(uri.scheme)) {
      return const SizedBox.shrink();
    }
    return InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog.fullscreen(
          child: Scaffold(
            appBar: AppBar(
              title: Text(label),
              leading: CloseButton(onPressed: () => Navigator.pop(ctx)),
            ),
            body: Center(
              child: InteractiveViewer(
                maxScale: 5,
                child: OriginMedia(
                  url: url,
                  fit: BoxFit.contain,
                  semanticLabel: label,
                ),
              ),
            ),
          ),
        ),
      ),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: OriginMedia(
          url: url,
          fit: height == null ? BoxFit.contain : BoxFit.cover,
          semanticLabel: label,
        ),
      ),
    );
  }
}

class ServiceIntroduction extends StatelessWidget {
  const ServiceIntroduction({super.key, required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => MarkdownBody(
    data: text,
    selectable: true,
    imageBuilder: (uri, title, alt) => ServicePhoto(
      url: uri.toString(),
      label: alt?.isNotEmpty == true ? alt! : '服务介绍图片',
    ),
  );
}

/// Keep only visible prose when a player explicitly copies the introduction.
String introductionText(String input) {
  String visible(md.Node node) {
    if (node is md.Text) return node.text.replaceAll(RegExp(r'<[^>]+>'), '');
    if (node is! md.Element || node.tag == 'img') return '';
    return (node.children ?? [])
        .map(visible)
        .join(node.tag == 'ul' || node.tag == 'ol' ? '\n' : '');
  }

  return md.Document(encodeHtml: false)
      .parseLines(input.split('\n'))
      .map(visible)
      .where((s) => s.trim().isNotEmpty)
      .join('\n\n');
}
