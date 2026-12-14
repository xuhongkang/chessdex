import 'package:chessdex/automation/adapters/platform_adapter.dart';
import 'package:chessdex/coach/coach_cast.dart';
import 'package:chessdex/objectives/objective_defs.dart';
import 'package:chessdex/practice/practice_opponents.dart';

/// Online, Fundamentals is recommended while the player's best rating in
/// every time control is under this.
const fundamentalsBelow = 1200;

/// The player's best rating across time controls (null: unknown).
int? bestRating(PlayerProfile? profile) {
  final all = [...?profile?.ratings.values, ?profile?.rating];
  return all.isEmpty ? null : all.reduce((a, b) => a > b ? a : b);
}

/// Whether to mark Fundamentals as recommended. Practice: until the player
/// beats an opponent of the third tier or above. Online: while their best
/// rating is under [fundamentalsBelow].
bool recommendFundamentals({
  required bool practice,
  Iterable<PracticeOpponent> beaten = const [],
  PlayerProfile? profile,
}) {
  if (practice) {
    return !beaten.any((o) => o.tier.index >= PracticeTier.bishop.index);
  }
  final best = bestRating(profile);
  return best != null && best < fundamentalsBelow;
}

/// Coaches who train [objective] (all of them when null).
List<CoachId> coachesFor(Objective? objective) => [
  for (final c in CoachId.values)
    if (objective == null || c.objectives.contains(objective)) c,
];
