import 'dart:async';

import 'package:diya/app/injection.dart';
import 'package:diya/app/router/app_router.dart';
import 'package:diya/app/router/restore_scope.dart';
import 'package:diya/app/router/routes.dart';
import 'package:diya/app/startup/bell_keeper.dart';
import 'package:diya/app/startup/plan_refresher.dart';
import 'package:diya/app/startup/startup_cubit.dart';
import 'package:diya/app/startup/startup_failed_page.dart';
import 'package:diya/app/startup/startup_state.dart';
import 'package:diya/app/still_page_transitions.dart';
import 'package:diya/core/bell/bell.dart';
import 'package:diya/core/result/result.dart';
import 'package:diya/core/theme/app_theme.dart';
import 'package:diya/core/time/moment_cubit.dart';
import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/record/domain/entities/backup.dart';
import 'package:diya/features/record/domain/repositories/backup_repository.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class DiyaApp extends StatefulWidget {
  const new({super.key});

  @override
  State<DiyaApp> createState() => _DiyaAppState();
}

class _DiyaAppState extends State<DiyaApp> {
  late StartupCubit _startup;
  GoRouter? _router;
  PlanRefresher? _planRefresher;
  BellKeeper? _bellKeeper;
  StreamSubscription<BellPlace>? _bellTaps;
  bool _isHoldingFirstFrame = true;
  bool _isRestoring = false;
  String? _restoreFailure;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    _startup = _start();
    // Android's launch screen stays until the first frame, so no wrong page
    // flashes while the plan and the journey are read.
    RendererBinding.instance.deferFirstFrame();
  }

  @override
  void dispose() {
    _stopHelpers();
    _router?.dispose();
    unawaited(_startup.close());
    _releaseFirstFrame();
    super.dispose();
  }

  StartupCubit _start({bool isRetry = false}) =>
      StartupCubit(getIt(), getIt(), isRetry: isRetry)
        ..stream.listen(_onStartup);

  void _retry() {
    if (_startup.state != const StartupFailed(isRetrying: false)) return;
    unawaited(_startup.close());
    renewDependencies();
    setState(() => _startup = _start(isRetry: true));
  }

  /// Puts [backup] in place of everything, and opens the app anew.
  ///
  /// Whatever could still show or save something from before goes first: the
  /// pages, which send their last changes as they close, then the database and
  /// every object that uses it.
  Future<void> _restore(Backup backup) async {
    if (_isRestoring) return;
    setState(() => _isRestoring = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _stopHelpers();
    // The one that is set belongs to what is replaced.
    getIt<Bell>().cancel();
    _router?.dispose();
    _router = null;
    unawaited(_startup.close());

    _restoreFailure = await _replaceEverything(backup);
    if (!mounted) return;
    setState(() {
      _startup = _start();
      _isRestoring = false;
    });
  }

  /// Returns why it failed, or null.
  Future<String?> _replaceEverything(Backup backup) async {
    try {
      await retireDependencies();
    } on Object {
      return 'The backup could not be restored. Nothing has changed.';
    }
    return switch (await getIt<BackupRepository>().restore(backup)) {
      Ok() => null,
      Err(:final message) => message,
    };
  }

  void _onStartup(StartupState state) {
    if (!mounted) return;
    setState(() {
      if (state case StartupReady(:final hasBegun, :final totalDays)) {
        _router = createRouter(
          hasBegun: hasBegun,
          totalDays: totalDays,
          startsOnRecord: _restoreFailure != null,
        );
      }
    });
    // By the next frame the page has been built once. Today still has to read
    // its progress, which leaves the wall empty for a moment.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _releaseFirstFrame();
      if (state is StartupReady) _startHelpersOnceDrawn(state);
    });
  }

  /// The frame that has just ended may have been held back, so the next one is
  /// the first that the owner is sure to see.
  void _startHelpersOnceDrawn(StartupReady state) => WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (!mounted || state != _startup.state) return;
      _planRefresher = PlanRefresher(getIt());
      _bellKeeper = BellKeeper(getIt(), getIt(), getIt());
      _bellTaps = getIt<Bell>().taps.listen(
        (place) => _onBellTapped(place, state),
      );
    })
    ..ensureVisualUpdate();

  void _stopHelpers() {
    _planRefresher?.dispose();
    _planRefresher = null;
    _bellKeeper?.dispose();
    _bellKeeper = null;
    unawaited(_bellTaps?.cancel());
    _bellTaps = null;
  }

  void _onBellTapped(BellPlace place, StartupReady state) {
    final router = _router;
    if (router == null || !state.hasBegun.value) return;
    // Another app can start this one with a place that is in no plan.
    if (place.day < 1 || place.day > state.totalDays) return;
    openLotus(router, place);
  }

  void _releaseFirstFrame() {
    if (!_isHoldingFirstFrame) return;
    _isHoldingFirstFrame = false;
    RendererBinding.instance.allowFirstFrame();
  }

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => MomentCubit(),
    child: RestoreScope(
      onRestore: _restore,
      failure: _restoreFailure,
      child: _DiyaView(
        state: _isRestoring ? const StartupLoading() : _startup.state,
        router: _router,
        onRetry: _retry,
      ),
    ),
  );
}

class _DiyaView extends StatelessWidget {
  const new({required this.state, required this.router, required this.onRetry});

  static const _title = 'Diya';

  static final SystemUiOverlayStyle _systemBars = SystemUiOverlayStyle.light
      .copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      );

  final StartupState state;

  /// Set once [state] is ready.
  final GoRouter? router;

  final VoidCallback onRetry;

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
      child: switch (state) {
        // Only the wall. When the app starts, not even that is drawn.
        StartupLoading() => MaterialApp(
          title: _title,
          debugShowCheckedModeBanner: false,
          theme: theme,
          themeAnimationDuration: themeChange,
          home: const Scaffold(),
        ),
        StartupFailed(:final isRetrying) => MaterialApp(
          title: _title,
          debugShowCheckedModeBanner: false,
          theme: theme,
          themeAnimationDuration: themeChange,
          home: StartupFailedPage(onRetry: isRetrying ? null : onRetry),
        ),
        StartupReady() => MaterialApp.router(
          title: _title,
          debugShowCheckedModeBanner: false,
          theme: theme,
          themeAnimationDuration: themeChange,
          routerConfig: router,
        ),
      },
    );
  }
}
