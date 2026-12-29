import 'dart:ui' show lerpDouble;

import 'package:diya/core/time/prahar.dart';
import 'package:diya/shared/widgets/sky.dart';
import 'package:diya/shared/widgets/sky_painter.dart';
import 'package:diya/shared/widgets/sky_title.dart';
import 'package:material_ui/material_ui.dart';

/// The arched window at the top of Today: the hour's sky, the day's [title],
/// and one lamp on the sill for each target.
class SkyWindow extends StatefulWidget {
  const new({
    required this.prahar,
    required this.title,
    required this.lamps,
    super.key,
  });

  final Prahar prahar;
  final String title;

  /// Whether each lamp is lit. A change here lights or puts out a lamp, so a
  /// window for other lamps needs another key.
  final List<bool> lamps;

  @override
  State<SkyWindow> createState() => _SkyWindowState();
}

class _SkyWindowState extends State<SkyWindow> with TickerProviderStateMixin {
  static const _catching = Cubic(0.2, 1.5, 0.4, 1);

  late final AnimationController _fade;
  late final List<AnimationController> _flames;
  late Sky _from;
  late Sky _to;
  bool _isStill = false;

  @override
  void initState() {
    super.initState();
    _from = _to = Sky.of(widget.prahar);
    _fade = _finished(const Duration(milliseconds: 900));
    _flames = [
      for (final _ in widget.lamps)
        _finished(const Duration(milliseconds: 700)),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isStill = MediaQuery.disableAnimationsOf(context);
    if (_isStill) [_fade, ..._flames].forEach(_finish);
  }

  @override
  void didUpdateWidget(SkyWindow old) {
    super.didUpdateWidget(old);
    if (widget.prahar != old.prahar) {
      _from = _sky;
      _to = Sky.of(widget.prahar);
      _start(_fade);
    }
    for (final (i, isLit) in widget.lamps.indexed) {
      if (isLit == old.lamps[i]) continue;
      isLit ? _start(_flames[i]) : _finish(_flames[i]);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    for (final flame in _flames) {
      flame.dispose();
    }
    super.dispose();
  }

  AnimationController _finished(Duration duration) =>
      AnimationController(vsync: this, duration: duration, value: 1);

  void _start(AnimationController controller) {
    if (_isStill) return _finish(controller);
    controller.forward(from: 0);
  }

  void _finish(AnimationController controller) => controller.value = 1;

  Sky get _sky => Sky.lerp(_from, _to, Curves.ease.transform(_fade.value));

  double _flame(int i) => widget.lamps[i]
      ? lerpDouble(0.1, 1, _catching.transform(_flames[i].value))!
      : 0;

  @override
  Widget build(BuildContext context) {
    const drawing = SkyPainter.drawing;
    return AspectRatio(
      aspectRatio: drawing.width / drawing.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_fade, ..._flames]),
                    builder: (context, _) => CustomPaint(
                      painter: SkyPainter(
                        sky: _sky,
                        flames: [
                          for (var i = 0; i < _flames.length; i++) _flame(i),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                // The design shows the window 380 wide.
                top: 128 / 380 * width,
                child: AnimatedBuilder(
                  animation: _fade,
                  builder: (context, _) => SkyTitle(
                    title: widget.title,
                    caption: widget.prahar.caption,
                    color: _sky.colors.ink,
                    width: width,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
