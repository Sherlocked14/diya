import 'package:equatable/equatable.dart';

/// The whole journey, as one version of the plan describes it.
class Plan extends Equatable {
  const new({
    required this.formatVersion,
    required this.revision,
    required this.phases,
    required this.days,
  });

  /// The shape of the data, so an app never reads a plan it cannot understand.
  final int formatVersion;

  /// Which edition of the content this is.
  final int revision;

  final List<Phase> phases;

  final List<PlanDay> days;

  PlanDay day(int number) => days.firstWhere((day) => day.number == number);

  @override
  List<Object?> get props => [formatVersion, revision, phases, days];
}

class Phase extends Equatable {
  const new({required this.title, required this.from, required this.to});

  final String title;

  /// The first day in the phase.
  final int from;

  /// The last day in the phase.
  final int to;

  @override
  List<Object?> get props => [title, from, to];
}

class PlanDay extends Equatable {
  const new({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.isMilestone,
    required this.reading,
    required this.practice,
    required this.make,
    required this.questions,
    required this.targets,
    required this.verse,
    this.byHand,
  });

  final int number;
  final String title;
  final String subtitle;
  final bool isMilestone;
  final List<PlanItem> reading;
  final List<String> practice;
  final String make;

  /// The part to write without AI, on the days that have one.
  final String? byHand;

  /// Questions to be ready to answer.
  final List<String> questions;

  final List<PlanTarget> targets;
  final Verse verse;

  @override
  List<Object?> get props => [
    number,
    title,
    subtitle,
    isMilestone,
    reading,
    practice,
    make,
    byHand,
    questions,
    targets,
    verse,
  ];
}

/// Something to read before the day's work.
class PlanItem extends Equatable {
  const new({required this.id, required this.text});

  /// Stored progress points at this, so it never changes.
  final String id;

  final String text;

  @override
  List<Object?> get props => [id, text];
}

/// One lamp to light.
class PlanTarget extends Equatable {
  const new({
    required this.id,
    required this.text,
    required this.followsReading,
  });

  /// Stored progress points at this, so it never changes.
  final String id;

  final String text;

  /// The lamp lights and goes out with the day's reading list.
  final bool followsReading;

  @override
  List<Object?> get props => [id, text, followsReading];
}

class Verse extends Equatable {
  const new({
    required this.hindi,
    required this.urdu,
    required this.meaning,
    required this.poet,
  });

  /// The lines in Devanagari.
  final List<String> hindi;

  /// The lines in Urdu script, empty for poets who did not write in it.
  final List<String> urdu;

  final String meaning;
  final Poet poet;

  @override
  List<Object?> get props => [hindi, urdu, meaning, poet];
}

class Poet extends Equatable {
  const new({required this.name, required this.years, required this.note});

  final String name;
  final String years;
  final String note;

  @override
  List<Object?> get props => [name, years, note];
}
