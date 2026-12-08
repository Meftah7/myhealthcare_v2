library;

String hourLetterFor(DateTime time) =>
    String.fromCharCode('A'.codeUnitAt(0) + time.hour);

String departmentLetterFor(String departmentName) {
  final trimmed = departmentName.trim();
  return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
}
