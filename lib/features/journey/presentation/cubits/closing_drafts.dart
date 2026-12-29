import 'package:diya/features/journey/presentation/cubits/closing_draft.dart';

/// Keeps what was typed for each day that is not closed yet, while the app
/// runs. People leave the closing page to light a lamp they forgot.
class ClosingDrafts {
  final Map<int, ClosingDraft> _drafts = {};

  ClosingDraft? of(int day) => _drafts[day];

  void keep(int day, ClosingDraft draft) => _drafts[day] = draft;

  void forget(int day) => _drafts.remove(day);
}
