/// Writes "1 day", or "2 days" for any other [number] of [unit].
String counted(int number, String unit) =>
    number == 1 ? '1 $unit' : '$number ${unit}s';
