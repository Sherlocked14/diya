import 'package:diya/core/theme/space.dart';
import 'package:diya/features/plan/presentation/cubits/day_cubit.dart';
import 'package:diya/features/plan/presentation/cubits/day_state.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/content_width.dart';
import 'package:diya/shared/widgets/diya_link.dart';
import 'package:diya/shared/widgets/unreadable_page.dart';
import 'package:diya/shared/widgets/verse_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// The verse of one day, alone on its page.
class VersePage extends StatelessWidget {
  const new({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => BlocBuilder<DayCubit, DayState>(
    builder: (context, state) => switch (state) {
      DayLoading() => const Scaffold(),
      DayFailed() => UnreadablePage(onRetry: context.read<DayCubit>().retry),
      DayReady(:final day) => CentredPage(
        top: Space.pageTop,
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VerseView(verse: day.verse),
                const SizedBox(height: Space.l),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DiyaLink(label: 'Back', onPressed: onBack),
                ),
              ],
            ),
          ),
        ],
      ),
    },
  );
}
