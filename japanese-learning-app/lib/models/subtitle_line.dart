class SubtitleLine {
  final String text;
  final Duration startTime;
  final Duration endTime;

  SubtitleLine({
    required this.text,
    required this.startTime,
    required this.endTime,
  });

  bool isActiveAt(Duration position) {
    return position >= startTime && position <= endTime;
  }
}