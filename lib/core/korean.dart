/// Picks the right Korean particle for a word, e.g. 소파를 / 화분을.
String withParticle(String word, String afterConsonant, String afterVowel) {
  if (word.isEmpty) return word + afterVowel;
  final code = word.codeUnitAt(word.length - 1);
  const first = 0xAC00, last = 0xD7A3;
  if (code < first || code > last) return word + afterVowel;
  final hasFinal = (code - first) % 28 != 0;
  return word + (hasFinal ? afterConsonant : afterVowel);
}

/// Time left in words: "5시간 12분", "42분", "30초".
String formatLeft(Duration d) {
  if (d.inHours >= 1) return '${d.inHours}시간 ${d.inMinutes % 60}분';
  if (d.inMinutes >= 1) return '${d.inMinutes}분';
  return '${d.inSeconds < 1 ? 1 : d.inSeconds}초';
}
