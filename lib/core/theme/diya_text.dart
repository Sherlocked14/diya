import 'package:diya/core/theme/diya_colors.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// The text styles. Only [section] has a colour; the rest take the colour of
/// the place they are in.
class DiyaText extends ThemeExtension<DiyaText> with Equatable {
  const new({
    required this.hero,
    required this.heroLong,
    required this.title,
    required this.section,
    required this.body,
    required this.target,
    required this.small,
    required this.verseHindi,
    required this.verseHindiBelow,
    required this.verseUrdu,
  });

  static const standard = DiyaText(
    hero: TextStyle(
      fontFamily: _rozha,
      fontSize: 50,
      height: 1,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    heroLong: TextStyle(
      fontFamily: _rozha,
      fontSize: 33,
      height: 1.1,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    title: TextStyle(
      fontFamily: _rozha,
      fontSize: 34,
      height: 1.12,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    section: TextStyle(
      fontFamily: _rozha,
      fontSize: 21,
      height: 1.2,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
      color: DiyaColors.lampGold,
    ),
    body: TextStyle(
      fontFamily: _mukta,
      fontSize: 16,
      height: 1.5,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    target: TextStyle(
      fontFamily: _mukta,
      fontSize: 17,
      height: 1.5,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    small: TextStyle(
      fontFamily: _mukta,
      fontSize: 15,
      height: 1.5,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    verseHindi: TextStyle(
      fontFamily: _rozha,
      fontSize: 25,
      height: 1.5,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    verseHindiBelow: TextStyle(
      fontFamily: _mukta,
      fontSize: 18,
      height: 1.6,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
    verseUrdu: TextStyle(
      fontFamily: 'NotoNastaliqUrdu',
      fontSize: 25,
      height: 2.35,
      letterSpacing: 0,
      fontWeight: FontWeight.w400,
    ),
  );

  static const _rozha = 'RozhaOne';
  static const _mukta = 'Mukta';

  /// The day's title over the sky.
  final TextStyle hero;

  /// The same title when it is too long for [hero].
  final TextStyle heroLong;

  final TextStyle title;
  final TextStyle section;
  final TextStyle body;

  /// Something to do today, beside its lamp.
  final TextStyle target;

  final TextStyle small;
  final TextStyle verseHindi;

  /// Hindi shown under the same verse in Urdu.
  final TextStyle verseHindiBelow;

  /// Urdu at its largest.
  final TextStyle verseUrdu;

  @override
  DiyaText copyWith({
    TextStyle? hero,
    TextStyle? heroLong,
    TextStyle? title,
    TextStyle? section,
    TextStyle? body,
    TextStyle? target,
    TextStyle? small,
    TextStyle? verseHindi,
    TextStyle? verseHindiBelow,
    TextStyle? verseUrdu,
  }) => DiyaText(
    hero: hero ?? this.hero,
    heroLong: heroLong ?? this.heroLong,
    title: title ?? this.title,
    section: section ?? this.section,
    body: body ?? this.body,
    target: target ?? this.target,
    small: small ?? this.small,
    verseHindi: verseHindi ?? this.verseHindi,
    verseHindiBelow: verseHindiBelow ?? this.verseHindiBelow,
    verseUrdu: verseUrdu ?? this.verseUrdu,
  );

  @override
  DiyaText lerp(DiyaText? other, double t) {
    if (other == null) return this;
    TextStyle mix(TextStyle from, TextStyle to) => TextStyle.lerp(from, to, t)!;
    return DiyaText(
      hero: mix(hero, other.hero),
      heroLong: mix(heroLong, other.heroLong),
      title: mix(title, other.title),
      section: mix(section, other.section),
      body: mix(body, other.body),
      target: mix(target, other.target),
      small: mix(small, other.small),
      verseHindi: mix(verseHindi, other.verseHindi),
      verseHindiBelow: mix(verseHindiBelow, other.verseHindiBelow),
      verseUrdu: mix(verseUrdu, other.verseUrdu),
    );
  }

  @override
  List<Object?> get props => [
    hero,
    heroLong,
    title,
    section,
    body,
    target,
    small,
    verseHindi,
    verseHindiBelow,
    verseUrdu,
  ];
}
