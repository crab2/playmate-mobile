import 'voice_room_models.dart';

enum UserWorkspace { player, companion }

enum CompanionApplicationStatus { notApplied, pending, approved, rejected }

enum CompanionOrderStage {
  interview,
  interviewCompleted,
  publicPool,
  waiting,
  inProgress,
  completed,
}

class CompanionWorkOrder {
  const CompanionWorkOrder({
    required this.id,
    required this.number,
    required this.playerName,
    required this.serviceName,
    required this.durationLabel,
    required this.schedule,
    required this.amount,
    required this.game,
    required this.note,
    required this.stage,
    this.statusLabel,
    this.companionId,
    this.companionName,
    this.companionAvatarAsset,
    this.inviteMode,
  });

  final String id;
  final String number;
  final String playerName;
  final String serviceName;
  final String durationLabel;
  final String schedule;
  final int amount;
  final String game;
  final String note;
  final CompanionOrderStage stage;
  final String? statusLabel;
  final String? companionId;
  final String? companionName;
  final String? companionAvatarAsset;
  final CompanionInviteMode? inviteMode;
}

enum CompanionIncomeStatus { pending, confirmed, processing }

class CompanionIncomeEntry {
  const CompanionIncomeEntry({
    required this.id,
    required this.title,
    required this.reference,
    required this.amount,
    required this.status,
  });

  final String id;
  final String title;
  final String reference;
  final int amount;
  final CompanionIncomeStatus status;
}
