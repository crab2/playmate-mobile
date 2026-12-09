import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../features/account/profile_text.dart';
import '../twitch_discovery_ui.dart';

/// 生日选择弹窗的返回结果：区分「取消」「清空」与「选定日期」。
class BirthdayPickerResult {
  const BirthdayPickerResult._(this.value, {required this.cleared});

  const BirthdayPickerResult.selected(String value)
    : this._(value, cleared: false);

  const BirthdayPickerResult.cleared() : this._(null, cleared: true);

  final String? value;
  final bool cleared;
}

/// 简体中文生日滚轮选择器，严格限制范围为 `1900-01-01` 至北京时间当天。
Future<BirthdayPickerResult?> showBirthdayPickerSheet(
  BuildContext context, {
  String? initialValue,
  DateTime? now,
}) {
  final minDate = DateTime(1900, 1, 1);
  final maxDate = shanghaiToday(now);
  final parsedInitial = initialValue != null && initialValue.isNotEmpty
      ? parseCalendarDate(initialValue)
      : null;
  var initial = parsedInitial ?? DateTime(2000, 1, 1);
  if (initial.isBefore(minDate)) initial = minDate;
  if (initial.isAfter(maxDate)) initial = maxDate;

  return showTwitchModalSheet<BirthdayPickerResult>(
    context,
    builder: (sheetContext) => _BirthdayPickerContent(
      minDate: minDate,
      maxDate: maxDate,
      initialDate: initial,
      allowClear: initialValue != null && initialValue.isNotEmpty,
    ),
  );
}

class _BirthdayPickerContent extends StatefulWidget {
  const _BirthdayPickerContent({
    required this.minDate,
    required this.maxDate,
    required this.initialDate,
    required this.allowClear,
  });

  final DateTime minDate;
  final DateTime maxDate;
  final DateTime initialDate;
  final bool allowClear;

  @override
  State<_BirthdayPickerContent> createState() => _BirthdayPickerContentState();
}

class _BirthdayPickerContentState extends State<_BirthdayPickerContent> {
  late int _year = widget.initialDate.year;
  late int _month = widget.initialDate.month;
  late int _day = widget.initialDate.day;

  late final FixedExtentScrollController _yearController =
      FixedExtentScrollController(initialItem: _year - widget.minDate.year);
  late final FixedExtentScrollController _monthController =
      FixedExtentScrollController(initialItem: _month - 1);
  late final FixedExtentScrollController _dayController =
      FixedExtentScrollController(initialItem: _day - 1);

  int get _maxMonth => _year == widget.maxDate.year ? widget.maxDate.month : 12;

  int get _maxDay {
    final daysInMonth = DateUtils.getDaysInMonth(_year, _month);
    if (_year == widget.maxDate.year && _month == widget.maxDate.month) {
      return widget.maxDate.day < daysInMonth
          ? widget.maxDate.day
          : daysInMonth;
    }
    return daysInMonth;
  }

  String get _formatted => formatCalendarDate(DateTime(_year, _month, _day));

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  void _syncBounds() {
    if (_month > _maxMonth) {
      _month = _maxMonth;
      if (_monthController.hasClients) {
        _monthController.jumpToItem(_month - 1);
      }
    }
    if (_day > _maxDay) {
      _day = _maxDay;
      if (_dayController.hasClients) {
        _dayController.jumpToItem(_day - 1);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final yearCount = widget.maxDate.year - widget.minDate.year + 1;
    final monthCount = _maxMonth;
    final dayCount = _maxDay;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: OriginColors.secondary,
                  ),
                  child: const Text('取消'),
                ),
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        '选择生日',
                        style: TextStyle(
                          color: OriginColors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatted,
                        style: const TextStyle(
                          color: OriginColors.signal,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    BirthdayPickerResult.selected(_formatted),
                  ),
                  child: const Text('确定'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 204,
              child: CupertinoTheme(
                data: const CupertinoThemeData(
                  brightness: Brightness.dark,
                  textTheme: CupertinoTextThemeData(
                    pickerTextStyle: TextStyle(
                      color: OriginColors.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: CupertinoPicker(
                        key: const Key('birthday-year-picker'),
                        scrollController: _yearController,
                        itemExtent: 38,
                        onSelectedItemChanged: (index) {
                          setState(() {
                            _year = widget.minDate.year + index;
                            _syncBounds();
                          });
                        },
                        children: [
                          for (var i = 0; i < yearCount; i++)
                            Center(child: Text('${widget.minDate.year + i} 年')),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: CupertinoPicker(
                        key: const Key('birthday-month-picker'),
                        scrollController: _monthController,
                        itemExtent: 38,
                        onSelectedItemChanged: (index) {
                          setState(() {
                            _month = index + 1;
                            _syncBounds();
                          });
                        },
                        children: [
                          for (var m = 1; m <= monthCount; m++)
                            Center(child: Text('$m 月')),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: CupertinoPicker(
                        key: const Key('birthday-day-picker'),
                        scrollController: _dayController,
                        itemExtent: 38,
                        onSelectedItemChanged: (index) {
                          setState(() => _day = index + 1);
                        },
                        children: [
                          for (var d = 1; d <= dayCount; d++)
                            Center(child: Text('$d 日')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.allowClear) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pop(context, const BirthdayPickerResult.cleared()),
                icon: const Icon(Icons.clear_rounded, size: 16),
                label: const Text('清除已选日期'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 42),
                  foregroundColor: OriginColors.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
