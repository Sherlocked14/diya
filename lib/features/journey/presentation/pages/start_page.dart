import 'package:diya/core/theme/space.dart';
import 'package:diya/core/theme/theme_context.dart';
import 'package:diya/features/journey/presentation/cubits/start_cubit.dart';
import 'package:diya/features/journey/presentation/cubits/start_state.dart';
import 'package:diya/features/journey/presentation/widgets/day_stepper.dart';
import 'package:diya/shared/widgets/centred_page.dart';
import 'package:diya/shared/widgets/diya_button.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// First launch, where the owner says which day they are on.
class StartPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<StartCubit, StartState>(
    builder: (context, state) => switch (state) {
      StartLoading() => const Scaffold(),
      StartChoosing() => _Choosing(state),
    },
  );
}

class _Choosing extends StatelessWidget {
  const new(this.state);

  final StartChoosing state;

  @override
  Widget build(BuildContext context) {
    final StartChoosing(:day, :lastDay, :isSaving, :hasFailed) = state;
    final cubit = context.read<StartCubit>();
    final text = context.text;
    return CentredPage(
      children: [
        Semantics(
          header: true,
          child: Text('Which day are you on?', style: text.title),
        ),
        const SizedBox(height: Space.s),
        Text(
          'Earlier days are marked as finished.',
          style: text.body.copyWith(color: context.colors.soft),
        ),
        const SizedBox(height: Space.l),
        DayStepper(
          day: day.number,
          onEarlier: isSaving || day.number == 1 ? null : cubit.earlier,
          onLater: isSaving || day.number == lastDay ? null : cubit.later,
        ),
        const SizedBox(height: Space.m),
        Text('${day.title}. ${day.subtitle}.', style: text.body),
        const SizedBox(height: Space.xl),
        DiyaButton(label: 'Begin', onPressed: isSaving ? null : cubit.begin),
        if (hasFailed) ...[
          const SizedBox(height: Space.m),
          Semantics(
            liveRegion: true,
            child: Text(
              'That could not be saved. Try again.',
              style: text.body,
            ),
          ),
        ],
      ],
    );
  }
}
