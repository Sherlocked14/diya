import 'package:diya/core/theme/diya_colors.dart';
import 'package:diya/core/theme/diya_text.dart';
import 'package:material_ui/material_ui.dart';

extension ThemeContext on BuildContext {
  DiyaColors get colors => Theme.of(this).extension<DiyaColors>()!;

  DiyaText get text => Theme.of(this).extension<DiyaText>()!;
}
