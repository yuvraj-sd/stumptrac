import 'package:flutter/material.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/services/firestore_service.dart';

// ─── Aggregated Player Stats ───
class PlayerBattingStats {
  final String playerId;
  int matchesPlayed = 0;
  int inningsBatted = 0;
  int totalRuns = 0;
  int totalBallsFaced = 0;
  int totalDismissals = 0;
  int totalFours = 0;
  int totalSixes = 0;
  int highestScore = 0;
  bool highestScoreNotOut = false;

  PlayerBattingStats({required this.playerId});

  double get battingAverage => totalDismissals > 0 ? totalRuns / totalDismissals : totalRuns.toDouble();
  double get strikeRate => totalBallsFaced > 0 ? (totalRuns / totalBallsFaced) * 100 : 0.0;

  String get highestScoreDisplay =>
      '$highestScore${highestScoreNotOut ? '*' : ''}';
}

class PlayerBowlingStats {
  final String playerId;
  int totalWickets = 0;
  int totalRunsConceded = 0;
  int totalBallsBowled = 0;
  int totalDotBalls = 0;
  int totalMaidens = 0;
  int bestWickets = 0;
  int bestRunsForBestWickets = 999999;

  PlayerBowlingStats({required this.playerId});

  String get oversDisplay {
    int completedOvers = totalBallsBowled ~/ 6;
    int remainingBalls = totalBallsBowled % 6;
    return '$completedOvers.$remainingBalls';
  }

  double get economy => totalBallsBowled > 0
      ? totalRunsConceded / (totalBallsBowled / 6)
      : 0.0;

  double get bowlingAverage =>
      totalWickets > 0 ? totalRunsConceded / totalWickets : 0.0;

  String get bestBowlingFigures => '$bestWickets/$bestRunsForBestWickets';
}

// ─── Record Kings ───
class PlayerStatRecord {
  final String playerId;
  final num value;
  final String displayValue;

  PlayerStatRecord({required this.playerId, required this.value, required this.displayValue});
}

class RecordKings {
  List<PlayerStatRecord> mostSixes = [];
  List<PlayerStatRecord> mostFours = [];
  List<PlayerStatRecord> mostDotBalls = [];
  List<PlayerStatRecord> mostRunsConceded = [];
  List<PlayerStatRecord> bestEconomy = [];
  List<PlayerStatRecord> highestScores = [];
}

class StatsProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<PlayerBattingStats> _battingLeaderboard = [];
  List<PlayerBowlingStats> _bowlingLeaderboard = [];
  RecordKings _recordKings = RecordKings();
  bool _isLoading = false;

  List<PlayerBattingStats> get battingLeaderboard => _battingLeaderboard;
  List<PlayerBowlingStats> get bowlingLeaderboard => _bowlingLeaderboard;
  RecordKings get recordKings => _recordKings;
  bool get isLoading => _isLoading;

  Future<void> computeStats() async {
    _isLoading = true;
    notifyListeners();

    try {
      final matches = await _firestoreService.fetchAllMatches();

      // Maps to accumulate
      final Map<String, PlayerBattingStats> battingMap = {};
      final Map<String, PlayerBowlingStats> bowlingMap = {};
      final Map<String, Set<String>> matchesPlayedMap = {};

      for (final match in matches) {
        _processInnings(match, match.innings1, 1, battingMap, bowlingMap, matchesPlayedMap);
        _processInnings(match, match.innings2, 2, battingMap, bowlingMap, matchesPlayedMap);
      }

      // Set matches played
      for (final entry in matchesPlayedMap.entries) {
        if (battingMap.containsKey(entry.key)) {
          battingMap[entry.key]!.matchesPlayed = entry.value.length;
        }
      }

      // Sort leaderboards
      _battingLeaderboard = battingMap.values.toList()
        ..sort((a, b) => b.totalRuns.compareTo(a.totalRuns));

      _bowlingLeaderboard = bowlingMap.values.toList()
        ..sort((a, b) => b.totalWickets.compareTo(a.totalWickets));

      // Compute Record Kings
      _recordKings = RecordKings();

      // Most Sixes
      final sixesList = _battingLeaderboard.where((s) => s.totalSixes > 0).toList()
        ..sort((a, b) => b.totalSixes.compareTo(a.totalSixes));
      _recordKings.mostSixes = sixesList.take(3).map((s) => PlayerStatRecord(playerId: s.playerId, value: s.totalSixes, displayValue: '${s.totalSixes}')).toList();

      // Most Fours
      final foursList = _battingLeaderboard.where((s) => s.totalFours > 0).toList()
        ..sort((a, b) => b.totalFours.compareTo(a.totalFours));
      _recordKings.mostFours = foursList.take(3).map((s) => PlayerStatRecord(playerId: s.playerId, value: s.totalFours, displayValue: '${s.totalFours}')).toList();

      // Highest Individual Scores
      final highestList = _battingLeaderboard.where((s) => s.highestScore > 0).toList()
        ..sort((a, b) => b.highestScore.compareTo(a.highestScore));
      _recordKings.highestScores = highestList.take(3).map((s) => PlayerStatRecord(playerId: s.playerId, value: s.highestScore, displayValue: s.highestScoreDisplay)).toList();

      // Most Dot Balls
      final dotList = _bowlingLeaderboard.where((s) => s.totalDotBalls > 0).toList()
        ..sort((a, b) => b.totalDotBalls.compareTo(a.totalDotBalls));
      _recordKings.mostDotBalls = dotList.take(3).map((s) => PlayerStatRecord(playerId: s.playerId, value: s.totalDotBalls, displayValue: '${s.totalDotBalls} dots')).toList();

      // Best Economy Rate (min 1 over = 6 balls)
      final econList = _bowlingLeaderboard.where((s) => s.totalBallsBowled >= 6).toList()
        ..sort((a, b) => a.economy.compareTo(b.economy));
      _recordKings.bestEconomy = econList.take(3).map((s) => PlayerStatRecord(playerId: s.playerId, value: s.economy, displayValue: s.economy.toStringAsFixed(1))).toList();

      // Most Runs Conceded (Match Innings basis)
      List<PlayerStatRecord> expensiveBowlers = [];
      for (final match in matches) {
        for (final innings in [match.innings1, match.innings2]) {
          for (final bowler in innings.bowlingScorecard) {
            if (bowler.runsConceded > 0) {
              expensiveBowlers.add(PlayerStatRecord(playerId: bowler.playerId, value: bowler.runsConceded, displayValue: '${bowler.runsConceded} runs'));
            }
          }
        }
      }
      expensiveBowlers.sort((a, b) => b.value.compareTo(a.value));
      _recordKings.mostRunsConceded = expensiveBowlers.take(3).toList();
    } catch (e) {
      debugPrint('Stats computation error: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  void _processInnings(
    CricketMatch match,
    Innings innings,
    int inningsNumber,
    Map<String, PlayerBattingStats> battingMap,
    Map<String, PlayerBowlingStats> bowlingMap,
    Map<String, Set<String>> matchesPlayedMap,
  ) {
    // Process batting
    for (final entry in innings.battingScorecard) {
      final pid = entry.playerId;
      battingMap.putIfAbsent(pid, () => PlayerBattingStats(playerId: pid));
      matchesPlayedMap.putIfAbsent(pid, () => {});
      matchesPlayedMap[pid]!.add(match.matchId);

      final stats = battingMap[pid]!;
      if (entry.balls > 0 || entry.runs > 0) {
        stats.inningsBatted += 1;
      }
      stats.totalRuns += entry.runs;
      stats.totalBallsFaced += entry.balls;
      stats.totalFours += entry.fours;
      stats.totalSixes += entry.sixes;

      if (entry.dismissalStatus != 'Not Out' &&
          entry.dismissalStatus != 'Batting' &&
          entry.dismissalStatus != 'Yet to Bat') {
        stats.totalDismissals += 1;
      }

      // Highest score
      bool isNotOut = entry.dismissalStatus == 'Not Out';
      if (entry.runs > stats.highestScore) {
        stats.highestScore = entry.runs;
        stats.highestScoreNotOut = isNotOut;
      } else if (entry.runs == stats.highestScore && isNotOut) {
        stats.highestScoreNotOut = true;
      }
    }

    // Process bowling
    for (final entry in innings.bowlingScorecard) {
      final pid = entry.playerId;
      bowlingMap.putIfAbsent(pid, () => PlayerBowlingStats(playerId: pid));
      matchesPlayedMap.putIfAbsent(pid, () => {});
      matchesPlayedMap[pid]!.add(match.matchId);

      final stats = bowlingMap[pid]!;
      stats.totalWickets += entry.wickets;
      stats.totalRunsConceded += entry.runsConceded;
      stats.totalBallsBowled += entry.ballsBowled;
      stats.totalDotBalls += entry.dotBalls;
      stats.totalMaidens += entry.maidens;

      // Best bowling figures
      if (entry.wickets > stats.bestWickets ||
          (entry.wickets == stats.bestWickets &&
              entry.runsConceded < stats.bestRunsForBestWickets)) {
        stats.bestWickets = entry.wickets;
        stats.bestRunsForBestWickets = entry.runsConceded;
      }
    }

    // Also track match participation for all squad members
    final squad = match.battingSquad(inningsNumber);
    for (final pid in squad) {
      matchesPlayedMap.putIfAbsent(pid, () => {});
      matchesPlayedMap[pid]!.add(match.matchId);
    }
    final bowlSquad = match.bowlingSquad(inningsNumber);
    for (final pid in bowlSquad) {
      matchesPlayedMap.putIfAbsent(pid, () => {});
      matchesPlayedMap[pid]!.add(match.matchId);
    }
  }

  // Get individual player stats
  PlayerBattingStats? getPlayerBattingStats(String playerId) {
    try {
      return _battingLeaderboard.firstWhere((s) => s.playerId == playerId);
    } catch (_) {
      return null;
    }
  }

  PlayerBowlingStats? getPlayerBowlingStats(String playerId) {
    try {
      return _bowlingLeaderboard.firstWhere((s) => s.playerId == playerId);
    } catch (_) {
      return null;
    }
  }

  // Get combined stats for player profile
  Map<String, dynamic> getPlayerStats(String playerId) {
    final batting = getPlayerBattingStats(playerId);
    final bowling = getPlayerBowlingStats(playerId);

    return {
      'matchesPlayed': batting?.matchesPlayed ?? 0,
      'totalRuns': batting?.totalRuns ?? 0,
      'totalWickets': bowling?.totalWickets ?? 0,
      'battingAverage': batting?.battingAverage ?? 0.0,
      'strikeRate': batting?.strikeRate ?? 0.0,
      'highestScore': batting?.highestScore ?? 0,
      'ballsFaced': batting?.totalBallsFaced ?? 0,
      'totalFours': batting?.totalFours ?? 0,
      'totalSixes': batting?.totalSixes ?? 0,
      'runsConceded': bowling?.totalRunsConceded ?? 0,
      'economy': bowling?.economy ?? 0.0,
      'bestFigures': bowling?.bestBowlingFigures ?? '0/0',
    };
  }

  // Leaderboard queries
  List<Map<String, dynamic>> getBattingAverageLeaderboard(List playerList) {
    final result = _battingLeaderboard
        .where((s) => s.inningsBatted >= 1) // At least 1 inning
        .toList()
        ..sort((a, b) => b.battingAverage.compareTo(a.battingAverage));

    return result.take(10).map((s) => {
          'playerId': s.playerId,
          'value': s.battingAverage,
        }).toList();
  }

  List<Map<String, dynamic>> getBowlingAverageLeaderboard(List playerList) {
    final result = _bowlingLeaderboard
        .where((s) => s.totalWickets >= 1) // At least 1 wicket
        .toList()
        ..sort((a, b) => a.bowlingAverage.compareTo(b.bowlingAverage));

    return result.take(10).map((s) => {
          'playerId': s.playerId,
          'value': s.bowlingAverage,
        }).toList();
  }

  List<Map<String, dynamic>> getMostRunsLeaderboard(List playerList) {
    final result = _battingLeaderboard.toList()
      ..sort((a, b) => b.totalRuns.compareTo(a.totalRuns));

    return result.take(10).map((s) => {
          'playerId': s.playerId,
          'value': s.totalRuns,
        }).toList();
  }

  List<Map<String, dynamic>> getMostWicketsLeaderboard(List playerList) {
    final result = _bowlingLeaderboard.toList()
      ..sort((a, b) => b.totalWickets.compareTo(a.totalWickets));

    return result.take(10).map((s) => {
          'playerId': s.playerId,
          'value': s.totalWickets,
        }).toList();
  }
}