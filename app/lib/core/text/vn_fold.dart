// Accent-insensitive matching for Vietnamese ("không dấu cũng được").

const _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};

final Map<int, int> _map = {
  for (final e in _groups.entries)
    for (final r in e.value.runes) r: e.key.codeUnitAt(0),
};

/// Lower-cases [s] and strips Vietnamese diacritics (also combining marks
/// U+0300..U+036F, so NFD input folds the same way).
String foldVietnamese(String s) {
  final out = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    if (r >= 0x300 && r <= 0x36F) continue;
    out.writeCharCode(_map[r] ?? r);
  }
  return out.toString();
}

/// Whether [text] contains [query], ignoring case and diacritics.
bool vnContains(String text, String query) =>
    foldVietnamese(text).contains(foldVietnamese(query.trim()));
