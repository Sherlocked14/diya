import 'dart:math';

import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:material_ui/material_ui.dart';

/// A bar for each day of the plan. The diary below it has the exact hours.
class HoursChart extends StatelessWidget {
  const new({required this.hours, required this.totalDays, super.key});

  static const _height = 92.0;
  static const _gap = 5.0;

  /// The hours that fill the chart, unless a day had more.
  static const _full = 12;

  /// What a closed day without hours still shows. A day that is not closed
  /// shows nothing.
  static const _least = 2.0;

  /// By the number of the day, for closed days only. Never empty.
  final Map<int, int> hours;

  final int totalDays;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final soft = context.text.body.copyWith(color: colors.soft);
    final scale = _height / max(_full, hours.values.reduce(max));
    return Semantics(
      label: _spoken,
      image: true,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.creamOver(0.4))),
            ),
            child: SizedBox(
              height: _height,
              child: Row(
                spacing: _gap,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var day = 1; day <= totalDays; day++)
                    Expanded(
                      child: Container(
                        key: ValueKey(day),
                        height: switch (hours[day]) {
                          null => 0,
                          final worked => max(_least, worked * scale),
                        },
                        color: colors.clay,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text('Day 1', style: soft),
              Text('Day $totalDays', style: soft),
            ],
          ),
        ],
      ),
    );
  }

  String get _spoken {
    final least = hours.values.reduce(min);
    final most = hours.values.reduce(max);
    return least == most
        ? 'Hours of each closed day, always $most.'
        : 'Hours of each closed day, from $least to $most.';
  }
}
