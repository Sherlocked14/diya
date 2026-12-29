import 'package:diya/shared/widgets/above_keyboard.dart';
import 'package:diya/shared/widgets/diya_field.dart';
import 'package:material_ui/material_ui.dart';

/// Where the owner writes about the day.
class NotesField extends StatefulWidget {
  const new({
    required this.initialText,
    required this.hasFailed,
    required this.onChanged,
    required this.onHide,
    super.key,
  });

  /// Fills the field once. Later values are ignored, so that news never
  /// disturbs what is being typed.
  final String initialText;

  /// Whether the page shows that a save failed, which takes room from it.
  final bool hasFailed;

  final ValueChanged<String> onChanged;

  /// Called when the app leaves the screen, and may never come back.
  final VoidCallback onHide;

  @override
  State<NotesField> createState() => _NotesFieldState();
}

class _NotesFieldState extends State<NotesField> with WidgetsBindingObserver {
  late final TextEditingController _controller;
  late String _text;

  @override
  void initState() {
    super.initState();
    _text = widget.initialText;
    _controller = TextEditingController(text: _text)..addListener(_onEdit);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        widget.onHide();
      case AppLifecycleState.resumed || AppLifecycleState.inactive:
        break;
    }
  }

  void _onEdit() {
    // Moving the cursor comes here too.
    if (_controller.text == _text) return;
    _text = _controller.text;
    widget.onChanged(_text);
  }

  @override
  Widget build(BuildContext context) => AboveKeyboard(
    hasFailed: widget.hasFailed,
    child: DiyaField(
      label: 'Notes',
      hint: 'Anything worth keeping',
      controller: _controller,
      lines: 3,
    ),
  );
}
