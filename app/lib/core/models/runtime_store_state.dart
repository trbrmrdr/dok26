String formatRuntimeTimestampLabel(String? isoString, {DateTime? now}) {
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
