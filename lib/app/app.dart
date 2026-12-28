import 'dart:async';

import 'package:diya/app/injection.dart';
import 'package:diya/app/router/app_router.dart';
import 'package:diya/app/startup/startup_cubit.dart';
import 'package:diya/app/startup/startup_failed_page.dart';
import 'package:diya/app/startup/startup_state.dart';
import 'package:diya/app/still_page_transitions.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class DiyaApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => MomentCubit()),
      BlocProvider(create: (_) => StartupCubit(getIt(), getIt()), lazy: false),
    ],
    child: const _DiyaView(),
  );
}

class _DiyaView extends StatefulWidget {
  const new();

  @override
  State<_DiyaView> createState() => _DiyaViewState();
}

class _DiyaViewState extends State<_DiyaView> {
  static const _title = 'Diya';

  static final SystemUiOverlayStyle _systemBars = SystemUiOverlayStyle.light
      .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      );

  GoRouter? _router;
  bool _isHoldingFirstFrame = true;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    // Android's launch screen stays until the first frame, so no wrong page
    // flashes while the plan and the journey are read.
    RendererBinding.instance.deferFirstFrame();
  }

  @override
  void dispose() {
    _releaseFirstFrame();
    _router?.dispose();
    super.dispose();
  }

  void _releaseFirstFrame() {
    if (!_isHoldingFirstFrame) return;
    _isHoldingFirstFrame = false;
    RendererBinding.instance.allowFirstFrame();
  }

  void _onStartup(BuildContext context, StartupState state) {
    _releaseFirstFrame();
    if (state case StartupReady(:final totalDays)) {
      _router ??= createRouter(journey: getIt(), totalDays: totalDays);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prahar = context.select<MomentCubit, Prahar>(
      (cubit) => cubit.state.prahar,
    );
    final isStill = MediaQuery.disableAnimationsOf(context);
    final theme = AppTheme.of(prahar).copyWith(
      pageTransitionsTheme: isStill ? StillPageTransitions.theme : null,
    );
    final themeChange = isStill
        ? Duration.zero
        : const Duration(milliseconds: 900);

    return AnnotatedRegion(
      value: _systemBars,
      child: BlocConsumer<StartupCubit, StartupState>(
        listener: _onStartup,
        builder: (context, state) => switch (state) {
          StartupLoading() => const SizedBox.shrink(),
          StartupFailed(:final isRetrying) => MaterialApp(
            title: _title,
            debugShowCheckedModeBanner: false,
            theme: theme,
            themeAnimationDuration: themeChange,
            home: StartupFailedPage(
              onRetry: isRetrying ? null : context.read<StartupCubit>().retry,
            ),
          ),
          StartupReady() => MaterialApp.router(
            title: _title,
            debugShowCheckedModeBanner: false,
            theme: theme,
            themeAnimationDuration: themeChange,
            routerConfig: _router,
          ),
        },
      ),
    );
  }
}
