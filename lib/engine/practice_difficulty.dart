import 'package:chessdex/i18n/i18n.dart';

/// Practice strength tiers: think time per tier. How moves are chosen at a
/// given rating is [HumanStyle.forElo].
enum PracticeDifficulty {
  rating250(elo: 250, label: '250', subtitle: 'Novice'),
  rating500(elo: 500, label: '500', subtitle: 'Learner'),
  rating750(elo: 750, label: '750', subtitle: 'Casual'),
  beginner(elo: 1320, label: '1320', subtitle: 'Beginner'),
  intermediate(elo: 1500, label: '1500', subtitle: 'Intermediate'),
  club(elo: 1700, label: '1700', subtitle: 'Club'),
  advanced(elo: 1900, label: '1900', subtitle: 'Advanced'),
  expert(elo: 2100, label: '2100', subtitle: 'Expert'),
  master(elo: 2500, label: '2500', subtitle: 'Master');

  const PracticeDifficulty({
    required this.elo,
    required this.label,
    required String subtitle,
  }) : subtitleEn = subtitle;

  final int elo;
  final String label;

  /// The tier whose rating is closest to [elo].
  static PracticeDifficulty nearest(int elo) => values.reduce(
    (a, b) => (a.elo - elo).abs() <= (b.elo - elo).abs() ? a : b,
  );

  /// English [subtitle], for saved game records.
  final String subtitleEn;

  String get subtitle => switch (this) {
    rating250 => tr('Novice'),
    rating500 => tr('Learner'),
    rating750 => tr('Casual'),
    beginner => tr('Beginner'),
    intermediate => tr('Intermediate'),
    club => tr('Club'),
    advanced => tr('Advanced'),
    expert => tr('Expert'),
    master => tr('Master'),
  };

  /// Base think time per move.
  Duration get moveTime {
    return switch (this) {
      PracticeDifficulty.rating250 => const Duration(milliseconds: 400),
      PracticeDifficulty.rating500 => const Duration(milliseconds: 500),
      PracticeDifficulty.rating750 => const Duration(milliseconds: 700),
      PracticeDifficulty.beginner => const Duration(milliseconds: 900),
      PracticeDifficulty.intermediate => const Duration(milliseconds: 1200),
      PracticeDifficulty.club => const Duration(milliseconds: 1600),
      PracticeDifficulty.advanced => const Duration(milliseconds: 2500),
      PracticeDifficulty.expert => const Duration(milliseconds: 3500),
      PracticeDifficulty.master => const Duration(milliseconds: 5000),
    };
  }

  /// Longest the opponent spends on one move, however long you thought.
  Duration get thinkCeiling {
    return switch (this) {
      PracticeDifficulty.rating250 => const Duration(milliseconds: 1500),
      PracticeDifficulty.rating500 => const Duration(milliseconds: 1800),
      PracticeDifficulty.rating750 => const Duration(milliseconds: 2200),
      PracticeDifficulty.beginner => const Duration(seconds: 3),
      PracticeDifficulty.intermediate => const Duration(seconds: 4),
      PracticeDifficulty.club => const Duration(seconds: 6),
      PracticeDifficulty.advanced => const Duration(seconds: 8),
      PracticeDifficulty.expert => const Duration(seconds: 10),
      PracticeDifficulty.master => const Duration(seconds: 14),
    };
  }

  /// Think time for one reply: the base [moveTime] plus a share of the time
  /// the player just spent, capped at [thinkCeiling] and at [cap] (fast time
  /// controls), never below 300 ms.
  Duration thinkTimeFor(Duration playerThink, {Duration? cap}) {
    var ceiling = thinkCeiling.inMilliseconds;
    if (cap != null && cap.inMilliseconds < ceiling) {
      ceiling = cap.inMilliseconds;
    }
    final extra = (playerThink.inMilliseconds * 0.4).round();
    final ms = (moveTime.inMilliseconds + extra).clamp(
      300,
      ceiling < 300 ? 300 : ceiling,
    );
    return Duration(milliseconds: ms);
  }
}
