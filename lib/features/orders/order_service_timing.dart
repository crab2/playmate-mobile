import 'package:clock/clock.dart';

enum OrderServiceTimingStatus { notStarted, running, paused, finished }

class OrderServiceTiming {
  OrderServiceTiming({
    required this.status,
    this.elapsedSeconds,
    this.sampledAt,
  }) : _age = status == OrderServiceTimingStatus.running
           ? (clock.stopwatch()..start())
           : null;

  final OrderServiceTimingStatus status;
  final int? elapsedSeconds;
  final DateTime? sampledAt;
  final Stopwatch? _age;

  Duration? get elapsed {
    final seconds = elapsedSeconds;
    if (seconds == null) return null;
    return Duration(seconds: seconds) + (_age?.elapsed ?? Duration.zero);
  }
}

String formatServiceElapsed(Duration elapsed) {
  final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
  final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}
