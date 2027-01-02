import 'package:diya/core/time/prahar.dart';
import 'package:diya/features/journey/presentation/widgets/lake_painter.dart';
import 'package:diya/features/journey/presentation/widgets/lotus_painter.dart';
import 'package:diya/features/journey/presentation/widgets/slow_clock.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:material_ui/material_ui.dart';

/// The lake at one hour, with a lotus on it.
class LotusScene extends StatefulWidget {
  const new({required this.prahar, required this.openness, super.key});

  final Prahar prahar;

  /// Asked for each picture: 0 is a bud, and 1 an open lotus.
  final ValueGetter<double> openness;

  @override
  State<LotusScene> createState() => _LotusSceneState();
}

class _LotusSceneState extends State<LotusScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  late Sky _from;
  late Sky _to;
  bool _isStill = false;

  @override
  void initState() {
    super.initState();
    _from = _to = Sky.of(widget.prahar);
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    if (_isStill) _fade.value = 1;
  }

  @override
  void didUpdateWidget(LotusScene old) {
    super.didUpdateWidget(old);
    if (widget.prahar == old.prahar) return;
    _from = _sky;
    _to = Sky.of(widget.prahar);
    if (_isStill) return;
    _fade.forward(from: 0);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  /// In step with the colours of the page, which fade evenly.
  Sky get _sky => Sky.lerp(_from, _to, _fade.value);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SlowClock(
      builder: (context, seconds) => AnimatedBuilder(
        animation: _fade,
        builder: (context, _) {
          final sky = _sky;
          return CustomPaint(
            size: Size.infinite,
            painter: LakePainter(
              sky: sky,
              openness: widget.openness,
              seconds: seconds,
            ),
            foregroundPainter: LotusPainter(
              colors: sky.colors,
              openness: widget.openness,
              seconds: seconds,
            ),
          );
        },
      ),
    ),
  );
}
