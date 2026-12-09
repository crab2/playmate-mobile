import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'account_models.dart';

/// 与 PC 客户端 `profileText.ts` 和后端接口保持完全一致的资料校验口径。
const int profileNicknameMinCharacters = 2;
const int profileNicknameMaxCharacters = 10;

/// 与客户端资料接口的 Java 字符串长度校验一致（按 UTF-16 code units 计数）。
const int profileBioMaxLength = 100;
const int profileCityMaxLength = 64;
const int profileMaxFavoriteGames = 10;
const String earliestProfileBirthday = '1900-01-01';

final RegExp _calendarDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp _legacyGameSeparator = RegExp(r'[、,，;；]');

/// 按完整 Unicode 字素簇统计可见字符数，避免组合 Emoji 或附加符号被拆开计数。
int countProfileCharacters(String value) => value.characters.length;

/// 按完整 Unicode 字素簇截断文本，保证不破坏组合 Emoji。
String limitProfileCharacters(String value, int maxCharacters) {
  if (maxCharacters <= 0) return '';
  final chars = value.characters;
  if (chars.length <= maxCharacters) return value;
  return chars.take(maxCharacters).toString();
}

/// 昵称去除首尾空白后须为 2～10 个 Unicode 可见字符。
bool isProfileNicknameValid(String value) {
  final length = countProfileCharacters(value.trim());
  return length >= profileNicknameMinCharacters &&
      length <= profileNicknameMaxCharacters;
}

/// 按字素簇限制昵称长度的输入格式化器；在中文拼音组合输入期间不强行截断。
class ProfileNicknameInputFormatter extends TextInputFormatter {
  const ProfileNicknameInputFormatter([
    this.maxCharacters = profileNicknameMaxCharacters,
  ]);

  final int maxCharacters;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }
    if (countProfileCharacters(newValue.text) <= maxCharacters) {
      return newValue;
    }
    final truncated = limitProfileCharacters(newValue.text, maxCharacters);
    final baseOffset = newValue.selection.baseOffset.clamp(0, truncated.length);
    final extentOffset = newValue.selection.extentOffset.clamp(
      0,
      truncated.length,
    );
    return TextEditingValue(
      text: truncated,
      selection: TextSelection(
        baseOffset: baseOffset,
        extentOffset: extentOffset,
      ),
      composing: TextRange.empty,
    );
  }
}

/// 将日期格式化为 `YYYY-MM-DD`。
String formatCalendarDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// 严格解析 `YYYY-MM-DD` 公历日期，拒绝不存在的日期（如 `2000-02-30`）与 `0000` 年。
DateTime? parseCalendarDate(String value) {
  final trimmed = value.trim();
  if (!_calendarDatePattern.hasMatch(trimmed) || trimmed.startsWith('0000-')) {
    return null;
  }
  final parts = trimmed.split('-');
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  final date = DateTime(year, month, day);
  return formatCalendarDate(date) == trimmed ? date : null;
}

/// 返回北京时间（Asia/Shanghai, UTC+8）当天日期。
DateTime shanghaiToday([DateTime? now]) {
  final shanghai = (now ?? DateTime.now()).toUtc().add(
    const Duration(hours: 8),
  );
  return DateTime(shanghai.year, shanghai.month, shanghai.day);
}

/// 返回北京时间（Asia/Shanghai, UTC+8）当天 `YYYY-MM-DD` 字符串。
String shanghaiCalendarDate([DateTime? now]) =>
    formatCalendarDate(shanghaiToday(now));

/// 校验生日是否有效：公历合法日期且在 `1900-01-01` 至北京时间当天之间。
bool isValidProfileBirthday(String value, {DateTime? now}) {
  final trimmed = value.trim();
  if (parseCalendarDate(trimmed) == null) return false;
  if (trimmed.compareTo(earliestProfileBirthday) < 0) return false;
  if (trimmed.compareTo(shanghaiCalendarDate(now)) > 0) return false;
  return true;
}

/// 从 `favoriteGameCodes` 与历史展示名中恢复常玩游戏编码集合，与 PC `resolveFavoriteGameCodes` 一致。
Set<String> resolveFavoriteGameCodes(
  AccountProfile profile,
  List<FavoriteGameOption> options,
) {
  final codes = <String>{
    for (final code in profile.favoriteGameCodes)
      if (code.trim().isNotEmpty) code.trim(),
  };
  final legacyTokens = <String>{};
  for (final raw in profile.favoriteGames) {
    for (final token in raw.split(_legacyGameSeparator)) {
      final normalized = token.trim().toLowerCase();
      if (normalized.isNotEmpty) legacyTokens.add(normalized);
    }
  }
  for (final option in options) {
    if (legacyTokens.contains(option.code.toLowerCase()) ||
        legacyTokens.contains(option.name.toLowerCase())) {
      codes.add(option.code);
    }
  }
  return codes;
}

/// 仅生成发生变动的资料字段补丁，与 PC `buildAccountProfilePatch` 一致。
Map<String, dynamic> buildAccountProfilePatch(
  AccountProfile base,
  AccountProfile draft, {
  required bool sexLocked,
  bool birthdayLocked = false,
}) => draft.changesFrom(
  base,
  sexLocked: sexLocked,
  birthdayLocked: birthdayLocked,
);

/// 将补丁叠加到基线资料上，用于保存结果核对与演示环境本地应用。
AccountProfile applyAccountProfilePatch(
  AccountProfile base,
  Map<String, dynamic> patch, {
  List<FavoriteGameOption> options = const [],
}) {
  final optionNames = {
    for (final option in options) option.code: option.name,
  };
  List<String>? nextGameCodes;
  List<String>? nextGameNames;
  if (patch.containsKey('favoriteGameCodes') &&
      patch['favoriteGameCodes'] is List) {
    nextGameCodes = [
      for (final item in patch['favoriteGameCodes'] as List)
        if (item.toString().trim().isNotEmpty) item.toString().trim(),
    ];
    nextGameNames = [
      for (final code in nextGameCodes) optionNames[code] ?? code,
    ];
  }
  return base.copyWith(
    nickname: patch.containsKey('nickname')
        ? patch['nickname']?.toString() ?? ''
        : null,
    avatarUrl: patch.containsKey('avatar')
        ? patch['avatar']?.toString() ?? ''
        : null,
    sex: patch.containsKey('sex') && patch['sex'] is int
        ? patch['sex'] as int
        : null,
    city: patch.containsKey('city') ? patch['city']?.toString() ?? '' : null,
    bio: patch.containsKey('bio') ? patch['bio']?.toString() ?? '' : null,
    birthday: patch.containsKey('birthday')
        ? (patch['birthday']?.toString() ?? '')
        : null,
    birthdayKnown: patch.containsKey('birthday') ? true : null,
    favoriteGameCodes: nextGameCodes,
    favoriteGames: nextGameNames,
  );
}
