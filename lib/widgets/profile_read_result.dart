import 'package:flutter/material.dart';

/// Each account section can load or retry without hiding its neighbours.
class ProfileReadResult<T> extends StatelessWidget {
  const ProfileReadResult({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
  });
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(minHeight: 2),
        );
      }
      if (snapshot.hasError) {
        return Row(
          children: [
            Expanded(
              child: Text(
                '${snapshot.error}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('重试')),
          ],
        );
      }
      return builder(snapshot.requireData);
    },
  );
}
