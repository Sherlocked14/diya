/// Writes a number of [minutes] as "5 min", "1 h" or "1 h 20 min".
String timeSat(int minutes) => [
  if (minutes >= 60) '${minutes ~/ 60} h',
  if (minutes < 60 || minutes % 60 > 0) '${minutes % 60} min',
].join(' ');
