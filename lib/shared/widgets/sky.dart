import 'dart:ui';

import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:equatable/equatable.dart';

/// What the window looks out on at one hour, or between two.
final class Sky extends Equatable {
  const new({
    required this.colors,
    required this.sunAt,
    required this.starOpacity,
  });

  factory of(Prahar prahar) {
    final (sunAt, starOpacity) = switch (prahar) {
      Prahar.malkauns => (const Offset(198, 80), 1.0),
      Prahar.lalit => (const Offset(238, 231), 0.6),
      Prahar.bhairav => (const Offset(96, 225), 0.0),
      Prahar.todi => (const Offset(130, 94), 0.0),
      Prahar.sarang => (const Offset(170, 86), 0.0),
      Prahar.bhimpalasi => (const Offset(230, 217), 0.0),
      Prahar.yaman => (const Offset(250, 226), 0.0),
      Prahar.bihag => (const Offset(140, 82), 0.85),
    };
    return Sky(
      colors: DiyaColors.of(prahar),
      sunAt: sunAt,
      starOpacity: starOpacity,
    );
  }

  factory lerp(Sky from, Sky to, double t) => Sky(
    colors: from.colors.lerp(to.colors, t),
    sunAt: Offset.lerp(from.sunAt, to.sunAt, t)!,
    starOpacity: lerpDouble(from.starOpacity, to.starOpacity, t)!,
  );

  static const starColor = Color(0xFFF3ECD4);

  final DiyaColors colors;

  /// The centre of the sun or moon, in the drawing's own units.
  final Offset sunAt;

  final double starOpacity;

  @override
  List<Object?> get props => [colors, sunAt, starOpacity];
}
