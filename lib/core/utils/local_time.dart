String _two(int value) => value.toString().padLeft(2, '0');

/// Tanggal kalender lokal, `YYYY-MM-DD`
String localDay(DateTime time) =>
    '${time.year}-${_two(time.month)}-${_two(time.day)}';

/// Waktu lokal tanpa zona, `YYYY-MM-DDTHH:MM`
String localMinute(DateTime time) =>
    '${localDay(time)}T${_two(time.hour)}:${_two(time.minute)}';
