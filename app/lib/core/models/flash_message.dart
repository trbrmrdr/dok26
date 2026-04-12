enum FlashTone { info, success, danger }

class FlashMessage {
  const FlashMessage({
    required this.tone,
    required this.text,
  });

  final FlashTone tone;
  final String text;
}
