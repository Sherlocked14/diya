import 'package:diya/features/plan/domain/entities/plan.dart';
import 'package:json_annotation/json_annotation.dart';

part 'plan_model.g.dart';

@JsonSerializable()
class PlanModel {
  const new({
    required this.formatVersion,
    required this.revision,
    required this.phases,
    required this.days,
  });

  factory fromJson(Map<String, dynamic> json) => _$PlanModelFromJson(json);

  final int formatVersion;
  final int revision;
  final List<PhaseModel> phases;
  final List<PlanDayModel> days;

  Map<String, dynamic> toJson() => _$PlanModelToJson(this);

  Plan toEntity() => Plan(
    formatVersion: formatVersion,
    revision: revision,
    phases: [for (final phase in phases) phase.toEntity()],
    days: [for (final day in days) day.toEntity()],
  );
}

@JsonSerializable()
class PhaseModel {
  const new({required this.title, required this.from, required this.to});

  factory fromJson(Map<String, dynamic> json) => _$PhaseModelFromJson(json);

  final String title;
  final int from;
  final int to;

  Map<String, dynamic> toJson() => _$PhaseModelToJson(this);

  Phase toEntity() => Phase(title: title, from: from, to: to);
}

@JsonSerializable()
class PlanDayModel {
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

  factory fromEntity(PlanDay day) => PlanDayModel(
    number: day.number,
    title: day.title,
    subtitle: day.subtitle,
    isMilestone: day.isMilestone,
    reading: [for (final item in day.reading) PlanItemModel.fromEntity(item)],
    practice: day.practice,
    make: day.make,
    byHand: day.byHand,
    questions: day.questions,
    targets: [
      for (final target in day.targets) PlanTargetModel.fromEntity(target),
    ],
    verse: VerseModel.fromEntity(day.verse),
  );

  factory fromJson(Map<String, dynamic> json) => _$PlanDayModelFromJson(json);

  final int number;
  final String title;
  final String subtitle;
  final bool isMilestone;
  final List<PlanItemModel> reading;
  final List<String> practice;
  final String make;

  @JsonKey(includeIfNull: false)
  final String? byHand;

  final List<String> questions;
  final List<PlanTargetModel> targets;
  final VerseModel verse;

  Map<String, dynamic> toJson() => _$PlanDayModelToJson(this);

  PlanDay toEntity() => PlanDay(
    number: number,
    title: title,
    subtitle: subtitle,
    isMilestone: isMilestone,
    reading: [for (final item in reading) item.toEntity()],
    practice: practice,
    make: make,
    byHand: byHand,
    questions: questions,
    targets: [for (final target in targets) target.toEntity()],
    verse: verse.toEntity(),
  );
}

@JsonSerializable()
class PlanItemModel {
  const new({required this.id, required this.text});

  factory fromEntity(PlanItem item) =>
      PlanItemModel(id: item.id, text: item.text);

  factory fromJson(Map<String, dynamic> json) => _$PlanItemModelFromJson(json);

  final String id;
  final String text;

  Map<String, dynamic> toJson() => _$PlanItemModelToJson(this);

  PlanItem toEntity() => PlanItem(id: id, text: text);
}

@JsonSerializable()
class PlanTargetModel {
  const new({
    required this.id,
    required this.text,
    required this.followsReading,
  });

  factory fromEntity(PlanTarget target) => PlanTargetModel(
    id: target.id,
    text: target.text,
    followsReading: target.followsReading,
  );

  factory fromJson(Map<String, dynamic> json) =>
      _$PlanTargetModelFromJson(json);

  final String id;
  final String text;
  final bool followsReading;

  Map<String, dynamic> toJson() => _$PlanTargetModelToJson(this);

  PlanTarget toEntity() =>
      PlanTarget(id: id, text: text, followsReading: followsReading);
}

@JsonSerializable()
class VerseModel {
  const new({
    required this.hindi,
    required this.urdu,
    required this.meaning,
    required this.poet,
  });

  factory fromEntity(Verse verse) => VerseModel(
    hindi: verse.hindi,
    urdu: verse.urdu,
    meaning: verse.meaning,
    poet: PoetModel.fromEntity(verse.poet),
  );

  factory fromJson(Map<String, dynamic> json) => _$VerseModelFromJson(json);

  final List<String> hindi;
  final List<String> urdu;
  final String meaning;
  final PoetModel poet;

  Map<String, dynamic> toJson() => _$VerseModelToJson(this);

  Verse toEntity() =>
      Verse(hindi: hindi, urdu: urdu, meaning: meaning, poet: poet.toEntity());
}

@JsonSerializable()
class PoetModel {
  const new({required this.name, required this.years, required this.note});

  factory fromEntity(Poet poet) =>
      PoetModel(name: poet.name, years: poet.years, note: poet.note);

  factory fromJson(Map<String, dynamic> json) => _$PoetModelFromJson(json);

  final String name;
  final String years;
  final String note;

  Map<String, dynamic> toJson() => _$PoetModelToJson(this);

  Poet toEntity() => Poet(name: name, years: years, note: note);
}
