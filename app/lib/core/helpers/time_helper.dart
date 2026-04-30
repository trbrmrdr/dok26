class TimeHelper {
  TimeHelper._();

  static DateTime utcNow() => DateTime.now().toUtc();

  static String utcNowIso() => utcNow().toIso8601String();

  static bool isIsoOlderThanMinutes(String? isoString, int minutes) {
    return isIsoOlderThanSeconds(isoString, minutes * 60);
  }

  static bool isIsoOlderThanSeconds(String? isoString, int seconds) {
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    final threshold = seconds <= 0 ? 1 : seconds;
    return utcNow().difference(parsed) >= Duration(seconds: threshold);
  }

  static String formatNextDueLabel(String? isoString, int minutes) {
    return formatNextDueLabelSeconds(isoString, minutes * 60);
  }

  static String formatNextDueLabelSeconds(
    String? isoString,
    int seconds, {
    DateTime? now,
  }) {
    if (isoString == null || isoString.isEmpty) {
      return 'ожидаем первый запуск';
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return 'неизвестно';
    }
    final dueAt = parsed.add(Duration(seconds: seconds <= 0 ? 1 : seconds));
    final diff = dueAt.difference((now ?? utcNow()).toUtc());
    if (diff.inSeconds <= 0) {
      return 'доступно сейчас';
    }
    if (diff.inSeconds < 60) {
      return 'через ${diff.inSeconds} сек';
    }
    if (diff.inHours < 1) {
      return 'через ${diff.inMinutes} мин';
    }
    return 'через ${diff.inHours} ч';
  }

  static String formatTimestampLabel(String? isoString, {DateTime? now}) {
    if (isoString == null || isoString.isEmpty) {
      return 'ещё не было';
    }
    final parsed = DateTime.tryParse(isoString);
    if (parsed == null) {
      return 'неизвестно';
    }

    final local = parsed.toLocal();
    final diff = (now ?? DateTime.now()).difference(local);
    if (diff.inSeconds < 5) {
      return 'только что';
    }
    if (diff.inSeconds < 60) {
      return '${diff.inSeconds} сек назад';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} мин назад';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} ч назад';
    }

    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }
}
