/// Display formatting helpers (pure, unit-tested).
library;

/// `3:07`, `1:02:33`; `--:--` for null/negative.
String formatDuration(Duration? duration) {
  if (duration == null || duration.isNegative) return '--:--';
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  if (hours > 0) return '$hours:${two(minutes)}:${two(seconds)}';
  return '$minutes:${two(seconds)}';
}

/// Compact count: `999`, `1.2k`, `3.4M`.
String formatCount(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) {
    final v = value / 1000;
    return '${v.toStringAsFixed(v >= 100 ? 0 : 1)}k';
  }
  final v = value / 1000000;
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)}M';
}

/// Human file size: `4.2 MB`.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB'];
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 ? 0 : 1)} ${units[unit]}';
}

/// Relative date label for episodes/history: Today, Yesterday, 3d ago,
/// or an ISO date for older items.
String relativeDate(DateTime time, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final today = DateTime(reference.year, reference.month, reference.day);
  final day = DateTime(time.year, time.month, time.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return '${diff}d ago';
  if (diff < 30) return '${diff ~/ 7}w ago';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)}';
}

/// Strips HTML tags/entities from feed descriptions for plain display.
String stripHtml(String html) {
  var text = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p\s*>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&apos;': "'",
    '&nbsp;': ' ',
  };
  entities.forEach((key, value) => text = text.replaceAll(key, value));
  text = text.replaceAllMapped(
    RegExp(r'&#(\d+);'),
    (m) => String.fromCharCode(int.parse(m.group(1)!)),
  );
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// Guesses artist/title from a file name like `Artist - Title (2024).mp3`.
({String artist, String title}) parseFileName(String fileName) {
  var name = fileName.split('/').last.split('\\').last;
  final dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  name = name.replaceAll('_', ' ').trim();
  // Drop leading track numbers: "01. Title", "03 - Title".
  name = name.replaceFirst(RegExp(r'^\d{1,3}\s*[.\-]\s*'), '');
  final separator = name.indexOf(' - ');
  if (separator > 0) {
    return (
      artist: name.substring(0, separator).trim(),
      title: name.substring(separator + 3).trim(),
    );
  }
  return (artist: '', title: name.isEmpty ? 'Untitled' : name);
}

/// Supported local audio extensions for import.
const Set<String> audioExtensions = {
  'mp3',
  'm4a',
  'aac',
  'ogg',
  'oga',
  'opus',
  'flac',
  'wav',
  'webm',
};

bool isAudioFile(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0) return false;
  return audioExtensions.contains(path.substring(dot + 1).toLowerCase());
}
