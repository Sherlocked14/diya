import 'package:diya/core/time/prahar.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of one prahar.
class DiyaColors extends ThemeExtension<DiyaColors> with Equatable {
  const new({
    required this.wall,
    required this.ink,
    required this.cream,
    required this.soft,
    required this.gold,
    required this.onGold,
    required this.clay,
    required this.line,
    required this.field,
    required this.skyTop,
    required this.skyBottom,
    required this.sun,
    required this.hills,
  });

  new _hour({
    required this.wall,
    required this.ink,
    required this.skyTop,
    required this.skyBottom,
    required this.sun,
    required this.hills,
  }) : cream = _cream,
       gold = lampGold,
       onGold = const Color(0xFF33130A),
       clay = const Color(0xFFD9793A),
       soft = _tint(_cream, wall, 0.76),
       line = _tint(_cream, wall, 0.22),
       field = _tint(_cream, wall, 0.10);

  static DiyaColors of(Prahar p) => _hours[p]!;

  /// The one gold every hour shares.
  static const lampGold = Color(0xFFF2B33D);

  static const _cream = Color(0xFFFBEED6);

  static final Map<Prahar, DiyaColors> _hours = {
    Prahar.malkauns: DiyaColors._hour(
      wall: const Color(0xFF0A1228),
      ink: const Color(0xFFF3ECD4),
      skyTop: const Color(0xFF0F1B3F),
      skyBottom: const Color(0xFF2F4A7C),
      sun: const Color(0xFFF3ECD4),
      hills: const [Color(0xFF22365F), Color(0xFF172748), Color(0xFF0D1830)],
    ),
    Prahar.lalit: DiyaColors._hour(
      wall: const Color(0xFF1D1935),
      ink: const Color(0xFFF6E9E4),
      skyTop: const Color(0xFF2A2F5E),
      skyBottom: const Color(0xFFB6879A),
      sun: const Color(0xFFF3ECD4),
      hills: const [Color(0xFF5B4F7D), Color(0xFF40375F), Color(0xFF292342)],
    ),
    Prahar.bhairav: DiyaColors._hour(
      wall: const Color(0xFF5B1F3A),
      ink: const Color(0xFF4A1730),
      skyTop: const Color(0xFFE9B7A0),
      skyBottom: const Color(0xFFF6DFB4),
      sun: const Color(0xFFD8472F),
      hills: const [Color(0xFFB9808A), Color(0xFF8A4F68), Color(0xFF5A2C4B)],
    ),
    Prahar.todi: DiyaColors._hour(
      wall: const Color(0xFF243F3F),
      ink: const Color(0xFF17312F),
      skyTop: const Color(0xFFA9CBD0),
      skyBottom: const Color(0xFFF7E8C4),
      sun: const Color(0xFFE8762F),
      hills: const [Color(0xFFA9A884), Color(0xFF7B875F), Color(0xFF4C6148)],
    ),
    Prahar.sarang: DiyaColors._hour(
      wall: const Color(0xFF1F4A3A),
      ink: const Color(0xFF15382C),
      skyTop: const Color(0xFF7FC0C2),
      skyBottom: const Color(0xFFF3E6B8),
      sun: const Color(0xFFF2B33D),
      hills: const [Color(0xFF8FAE6B), Color(0xFF5F8A52), Color(0xFF37603F)],
    ),
    Prahar.bhimpalasi: DiyaColors._hour(
      wall: const Color(0xFF4A2914),
      ink: const Color(0xFF472510),
      skyTop: const Color(0xFFE7C98D),
      skyBottom: const Color(0xFFF5DFA6),
      sun: const Color(0xFFD9612B),
      hills: const [Color(0xFFC08A4D), Color(0xFF94602F), Color(0xFF633A20)],
    ),
    Prahar.yaman: DiyaColors._hour(
      wall: const Color(0xFF3A1430),
      ink: const Color(0xFFFFF6E2),
      skyTop: const Color(0xFF5C2F63),
      skyBottom: const Color(0xFFE28142),
      sun: const Color(0xFFF8CF5C),
      hills: const [Color(0xFFA2434F), Color(0xFF6F2947), Color(0xFF431A38)],
    ),
    Prahar.bihag: DiyaColors._hour(
      wall: const Color(0xFF151231),
      ink: const Color(0xFFF6ECD9),
      skyTop: const Color(0xFF1B1F4A),
      skyBottom: const Color(0xFF6A4B7F),
      sun: const Color(0xFFF3ECD4),
      hills: const [Color(0xFF46376B), Color(0xFF2F264F), Color(0xFF1D1836)],
    ),
  };

  final Color wall;

  /// The title over the sky.
  final Color ink;

  /// The main text on the wall.
  final Color cream;

  /// Quieter text on the wall.
  final Color soft;

  final Color gold;
  final Color onGold;
  final Color clay;

  /// Thin dividers.
  final Color line;

  /// The inside of a text field.
  final Color field;

  final Color skyTop;
  final Color skyBottom;
  final Color sun;

  /// From the farthest to the nearest.
  final List<Color> hills;

  /// An opaque colour, [opacity] of the way from the wall to cream.
  Color creamOver(double opacity) => _tint(cream, wall, opacity);

  // Opaque, so text keeps the contrast that was checked against the wall.
  static Color _tint(Color cream, Color wall, double opacity) =>
      Color.alphaBlend(cream.withValues(alpha: opacity), wall);

  @override
  DiyaColors copyWith({
    Color? wall,
    Color? ink,
    Color? cream,
    Color? soft,
    Color? gold,
    Color? onGold,
    Color? clay,
    Color? line,
    Color? field,
    Color? skyTop,
    Color? skyBottom,
    Color? sun,
    List<Color>? hills,
  }) => DiyaColors(
    wall: wall ?? this.wall,
    ink: ink ?? this.ink,
    cream: cream ?? this.cream,
    soft: soft ?? this.soft,
    gold: gold ?? this.gold,
    onGold: onGold ?? this.onGold,
    clay: clay ?? this.clay,
    line: line ?? this.line,
    field: field ?? this.field,
    skyTop: skyTop ?? this.skyTop,
    skyBottom: skyBottom ?? this.skyBottom,
    sun: sun ?? this.sun,
    hills: hills ?? this.hills,
  );

  @override
  DiyaColors lerp(DiyaColors? other, double t) {
    if (other == null) return this;
    Color mix(Color from, Color to) => Color.lerp(from, to, t)!;
    return DiyaColors(
      wall: mix(wall, other.wall),
      ink: mix(ink, other.ink),
      cream: mix(cream, other.cream),
      soft: mix(soft, other.soft),
      gold: mix(gold, other.gold),
      onGold: mix(onGold, other.onGold),
      clay: mix(clay, other.clay),
      line: mix(line, other.line),
      field: mix(field, other.field),
      skyTop: mix(skyTop, other.skyTop),
      skyBottom: mix(skyBottom, other.skyBottom),
      sun: mix(sun, other.sun),
      hills: [for (final (i, hill) in hills.indexed) mix(hill, other.hills[i])],
    );
  }

  @override
  List<Object?> get props => [
    wall,
    ink,
    cream,
    soft,
    gold,
    onGold,
    clay,
    line,
    field,
    skyTop,
    skyBottom,
    sun,
    hills,
  ];
}
