import 'package:cloud_firestore/cloud_firestore.dart';

int _parseInt(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) {
    final intValue = int.tryParse(value);
    if (intValue != null) return intValue;
    final doubleValue = double.tryParse(value);
    return doubleValue?.toInt() ?? 0;
  }
  return 0;
}

// ─── Batting Scorecard Entry ───
class BattingEntry {
  final String playerId;
  int runs;
  int balls;
  int fours;
  int sixes;
  String dismissalStatus;

  // Wicket Attribution
  String? dismissalType;
  String? bowlerId;
  String? bowlerName;
  String? fielderId;
  String? fielderName;
  String? dismissalText;

  BattingEntry({
    required this.playerId,
    this.runs = 0,
    this.balls = 0,
    this.fours = 0,
    this.sixes = 0,
    this.dismissalStatus = 'Yet to Bat',
    this.dismissalType,
    this.bowlerId,
    this.bowlerName,
    this.fielderId,
    this.fielderName,
    this.dismissalText,
  });

  double get strikeRate => balls > 0 ? (runs / balls) * 100 : 0.0;

  factory BattingEntry.fromMap(Map<String, dynamic> m) {
    return BattingEntry(
      playerId: m['player_id'] ?? '',
      runs: _parseInt(m['runs']),
      balls: _parseInt(m['balls']),
      fours: _parseInt(m['fours']),
      sixes: _parseInt(m['sixes']),
      dismissalStatus: m['dismissal_status'] ?? 'Yet to Bat',
      dismissalType: m['dismissal_type'],
      bowlerId: m['bowler_id'],
      bowlerName: m['bowler_name'],
      fielderId: m['fielder_id'],
      fielderName: m['fielder_name'],
      dismissalText: m['dismissal_text'],
    );
  }

  Map<String, dynamic> toMap() => {
        'player_id': playerId,
        'runs': runs,
        'balls': balls,
        'fours': fours,
        'sixes': sixes,
        'dismissal_status': dismissalStatus,
        'dismissal_type': dismissalType,
        'bowler_id': bowlerId,
        'bowler_name': bowlerName,
        'fielder_id': fielderId,
        'fielder_name': fielderName,
        'dismissal_text': dismissalText,
      };

  BattingEntry copyWith({
    String? playerId,
    int? runs,
    int? balls,
    int? fours,
    int? sixes,
    String? dismissalStatus,
    String? dismissalType,
    String? bowlerId,
    String? bowlerName,
    String? fielderId,
    String? fielderName,
    String? dismissalText,
  }) {
    return BattingEntry(
      playerId: playerId ?? this.playerId,
      runs: runs ?? this.runs,
      balls: balls ?? this.balls,
      fours: fours ?? this.fours,
      sixes: sixes ?? this.sixes,
      dismissalStatus: dismissalStatus ?? this.dismissalStatus,
      dismissalType: dismissalType ?? this.dismissalType,
      bowlerId: bowlerId ?? this.bowlerId,
      bowlerName: bowlerName ?? this.bowlerName,
      fielderId: fielderId ?? this.fielderId,
      fielderName: fielderName ?? this.fielderName,
      dismissalText: dismissalText ?? this.dismissalText,
    );
  }
}

// ─── Bowling Scorecard Entry ───
class BowlingEntry {
  final String playerId;
  int ballsBowled;
  int maidens;
  int runsConceded;
  int wickets;
  int dotBalls;

  // Track balls in current over for maiden calculation
  int _currentOverRuns = 0;
  int _currentOverBalls = 0;

  BowlingEntry({
    required this.playerId,
    this.ballsBowled = 0,
    this.maidens = 0,
    this.runsConceded = 0,
    this.wickets = 0,
    this.dotBalls = 0,
  });

  String get oversDisplay {
    int completedOvers = ballsBowled ~/ 6;
    int remainingBalls = ballsBowled % 6;
    return '$completedOvers.$remainingBalls';
  }

  double get economy {
    if (ballsBowled == 0) return 0.0;
    return runsConceded / (ballsBowled / 6);
  }

  factory BowlingEntry.fromMap(Map<String, dynamic> m) {
    return BowlingEntry(
      playerId: m['player_id'] ?? '',
      ballsBowled: _parseBallsFromOvers(m['overs']),
      maidens: _parseInt(m['maidens']),
      runsConceded: _parseInt(m['runs_conceded']),
      wickets: _parseInt(m['wickets']),
      dotBalls: _parseInt(m['dot_balls']),
    );
  }

  static int _parseBallsFromOvers(dynamic overs) {
    if (overs == null) return 0;
    if (overs is int) return overs * 6;
    if (overs is double) {
      int completedOvers = overs.floor();
      int extraBalls = ((overs - completedOvers) * 10).round();
      return completedOvers * 6 + extraBalls;
    }
    return 0;
  }

  Map<String, dynamic> toMap() => {
        'player_id': playerId,
        'overs': double.parse(oversDisplay),
        'maidens': maidens,
        'runs_conceded': runsConceded,
        'wickets': wickets,
        'dot_balls': dotBalls,
      };

  void resetCurrentOver() {
    _currentOverRuns = 0;
    _currentOverBalls = 0;
  }

  void addBallToCurrentOver(int runsThisBall) {
    _currentOverBalls++;
    _currentOverRuns += runsThisBall;
  }

  bool get isCurrentOverComplete => _currentOverBalls >= 6;

  bool get isCurrentOverMaiden => _currentOverBalls >= 6 && _currentOverRuns == 0;

  BowlingEntry copyWith({
    String? playerId,
    int? ballsBowled,
    int? maidens,
    int? runsConceded,
    int? wickets,
    int? dotBalls,
  }) {
    return BowlingEntry(
      playerId: playerId ?? this.playerId,
      ballsBowled: ballsBowled ?? this.ballsBowled,
      maidens: maidens ?? this.maidens,
      runsConceded: runsConceded ?? this.runsConceded,
      wickets: wickets ?? this.wickets,
      dotBalls: dotBalls ?? this.dotBalls,
    );
  }
}

// ─── Extras ───
class Extras {
  int wides;
  int noballs;
  int byes;
  int legbyes;

  Extras({this.wides = 0, this.noballs = 0, this.byes = 0, this.legbyes = 0});

  int get total => wides + noballs + byes + legbyes;

  factory Extras.fromMap(Map<String, dynamic> m) {
    return Extras(
      wides: _parseInt(m['wides']),
      noballs: _parseInt(m['noballs']),
      byes: _parseInt(m['byes']),
      legbyes: _parseInt(m['legbyes']),
    );
  }

  Map<String, dynamic> toMap() => {
        'wides': wides,
        'noballs': noballs,
        'byes': byes,
        'legbyes': legbyes,
      };
}

// ─── Innings ───
class Innings {
  int totalRuns;
  int totalWickets;
  int totalBallsBowled;
  int? target;
  List<BattingEntry> battingScorecard;
  List<BowlingEntry> bowlingScorecard;
  List<String> fallOfWickets;
  Extras extras;

  Innings({
    this.totalRuns = 0,
    this.totalWickets = 0,
    this.totalBallsBowled = 0,
    this.target,
    List<BattingEntry>? battingScorecard,
    List<BowlingEntry>? bowlingScorecard,
    List<String>? fallOfWickets,
    Extras? extras,
  })  : battingScorecard = battingScorecard ?? [],
        bowlingScorecard = bowlingScorecard ?? [],
        fallOfWickets = fallOfWickets ?? [],
        extras = extras ?? Extras();

  String get oversDisplay {
    int completedOvers = totalBallsBowled ~/ 6;
    int remainingBalls = totalBallsBowled % 6;
    return '$completedOvers.$remainingBalls';
  }

  factory Innings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return Innings();
    return Innings(
      totalRuns: _parseInt(m['total_runs']),
      totalWickets: _parseInt(m['total_wickets']),
      totalBallsBowled: _parseInt(m['total_balls_bowled']),
      target: m['target'] != null ? _parseInt(m['target']) : null,
      battingScorecard: (m['batting_scorecard'] as List<dynamic>?)
              ?.map((e) => BattingEntry.fromMap(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
      bowlingScorecard: (m['bowling_scorecard'] as List<dynamic>?)
              ?.map((e) => BowlingEntry.fromMap(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
      fallOfWickets: (m['fall_of_wickets'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      extras: Extras.fromMap(Map<String, dynamic>.from(m['extras'] ?? {})),
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'total_runs': totalRuns,
      'total_wickets': totalWickets,
      'total_balls_bowled': totalBallsBowled,
      'batting_scorecard': battingScorecard.map((e) => e.toMap()).toList(),
      'bowling_scorecard': bowlingScorecard.map((e) => e.toMap()).toList(),
      'fall_of_wickets': fallOfWickets,
      'extras': extras.toMap(),
    };
    if (target != null) map['target'] = target;
    return map;
  }
}

// ─── Config Rules ───
class ConfigRules {
  final int totalOvers;
  final int maxOversPerBowler;
  final int wideValue;
  final int noballValue;

  ConfigRules({
    this.totalOvers = 20,
    this.maxOversPerBowler = 4,
    this.wideValue = 1,
    this.noballValue = 1,
  });

  factory ConfigRules.fromMap(Map<String, dynamic> m) {
    final totalOvers = _parseInt(m['total_overs']);
    final maxOvers = _parseInt(m['max_overs_per_bowler']);
    final wideValue = _parseInt(m['wide_value']);
    final noballValue = _parseInt(m['noball_value']);

    return ConfigRules(
      totalOvers: totalOvers > 0 ? totalOvers : 20,
      maxOversPerBowler: maxOvers > 0 ? maxOvers : 4,
      wideValue: wideValue > 0 ? wideValue : 1,
      noballValue: noballValue > 0 ? noballValue : 1,
    );
  }

  Map<String, dynamic> toMap() => {
        'total_overs': totalOvers,
        'max_overs_per_bowler': maxOversPerBowler,
        'wide_value': wideValue,
        'noball_value': noballValue,
      };
}

// ─── Toss ───
class Toss {
  final String wonBy;
  final String decision;

  Toss({required this.wonBy, required this.decision});

  factory Toss.fromMap(Map<String, dynamic> m) {
    return Toss(
      wonBy: m['won_by'] ?? '',
      decision: m['decision'] ?? 'bat',
    );
  }

  Map<String, dynamic> toMap() => {
        'won_by': wonBy,
        'decision': decision,
      };
}

// ─── Super Over ───
class SuperOver {
  Innings innings1; // Team that batted second in main match
  Innings innings2; // Team that batted first in main match

  SuperOver({
    required this.innings1,
    required this.innings2,
  });

  factory SuperOver.fromMap(Map<String, dynamic>? m) {
    if (m == null) return SuperOver(innings1: Innings(), innings2: Innings());
    return SuperOver(
      innings1: Innings.fromMap(m['innings_1'] != null ? Map<String, dynamic>.from(m['innings_1']) : null),
      innings2: Innings.fromMap(m['innings_2'] != null ? Map<String, dynamic>.from(m['innings_2']) : null),
    );
  }

  Map<String, dynamic> toMap() => {
        'innings_1': innings1.toMap(),
        'innings_2': innings2.toMap(),
      };
}

// ─── Match Model ───
class CricketMatch {
  final String matchId;
  final DateTime dateTimestamp;
  String matchStatus;
  String liveBallStatus;
  final String teamAName;
  final String teamBName;
  final String teamACaptain;
  final String teamBCaptain;
  final Toss toss;
  final ConfigRules configRules;
  final List<String> teamAPlayers;
  final List<String> teamBPlayers;
  Innings innings1;
  Innings innings2;
  SuperOver? superOver;
  final String? creatorDeviceId;

  CricketMatch({
    required this.matchId,
    required this.dateTimestamp,
    required this.matchStatus,
    this.liveBallStatus = 'BALL',
    required this.teamAName,
    required this.teamBName,
    required this.teamACaptain,
    required this.teamBCaptain,
    required this.toss,
    required this.configRules,
    required this.teamAPlayers,
    required this.teamBPlayers,
    required this.innings1,
    required this.innings2,
    this.superOver,
    this.creatorDeviceId,
  });

  factory CricketMatch.fromSnapshot(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return CricketMatch(
      matchId: doc.id,
      dateTimestamp: (d['date_timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      matchStatus: d['match_status'] ?? 'live',
      liveBallStatus: d['live_ball_status'] ?? 'BALL',
      teamAName: d['team_a_name'] ?? '',
      teamBName: d['team_b_name'] ?? '',
      teamACaptain: d['team_a_captain'] ?? '',
      teamBCaptain: d['team_b_captain'] ?? '',
      toss: Toss.fromMap(Map<String, dynamic>.from(d['toss'] ?? {})),
      configRules: ConfigRules.fromMap(Map<String, dynamic>.from(d['config_rules'] ?? {})),
      teamAPlayers: List<String>.from(
          (d['squads'] as Map<String, dynamic>?)?['team_a_players'] ?? []),
      teamBPlayers: List<String>.from(
          (d['squads'] as Map<String, dynamic>?)?['team_b_players'] ?? []),
      innings1: Innings.fromMap(
          d['innings_1'] != null ? Map<String, dynamic>.from(d['innings_1']) : null),
      innings2: Innings.fromMap(
          d['innings_2'] != null ? Map<String, dynamic>.from(d['innings_2']) : null),
      superOver: d['super_over'] != null ? SuperOver.fromMap(Map<String, dynamic>.from(d['super_over'])) : null,
      creatorDeviceId: d['creator_device_id'],
    );
  }

  Map<String, dynamic> toMap() => {
        'date_timestamp': Timestamp.fromDate(dateTimestamp),
        'match_status': matchStatus,
        'live_ball_status': liveBallStatus,
        'team_a_name': teamAName,
        'team_b_name': teamBName,
        'team_a_captain': teamACaptain,
        'team_b_captain': teamBCaptain,
        'toss': toss.toMap(),
        'config_rules': configRules.toMap(),
        'squads': {
          'team_a_players': teamAPlayers,
          'team_b_players': teamBPlayers,
        },
        'innings_1': innings1.toMap(),
        'innings_2': innings2.toMap(),
        if (superOver != null) 'super_over': superOver!.toMap(),
        'creator_device_id': creatorDeviceId,
      };

  // Helper: determine batting team for a given innings
  String battingTeamName(int inningsNumber) {
    bool teamABatsFirst =
        (toss.wonBy == teamAName && toss.decision == 'bat') ||
        (toss.wonBy == teamBName && toss.decision == 'bowl');
    if (inningsNumber == 1 || inningsNumber == 4) {
      return teamABatsFirst ? teamAName : teamBName;
    } else {
      return teamABatsFirst ? teamBName : teamAName;
    }
  }

  String bowlingTeamName(int inningsNumber) {
    bool teamABatsFirst =
        (toss.wonBy == teamAName && toss.decision == 'bat') ||
        (toss.wonBy == teamBName && toss.decision == 'bowl');
    if (inningsNumber == 1 || inningsNumber == 4) {
      return teamABatsFirst ? teamBName : teamAName;
    } else {
      return teamABatsFirst ? teamAName : teamBName;
    }
  }

  List<String> battingSquad(int inningsNumber) {
    bool teamABatsFirst =
        (toss.wonBy == teamAName && toss.decision == 'bat') ||
        (toss.wonBy == teamBName && toss.decision == 'bowl');
    if (inningsNumber == 1 || inningsNumber == 4) {
      return teamABatsFirst ? teamAPlayers : teamBPlayers;
    } else {
      return teamABatsFirst ? teamBPlayers : teamAPlayers;
    }
  }

  List<String> bowlingSquad(int inningsNumber) {
    bool teamABatsFirst =
        (toss.wonBy == teamAName && toss.decision == 'bat') ||
        (toss.wonBy == teamBName && toss.decision == 'bowl');
    if (inningsNumber == 1 || inningsNumber == 4) {
      return teamABatsFirst ? teamBPlayers : teamAPlayers;
    } else {
      return teamABatsFirst ? teamAPlayers : teamBPlayers;
    }
  }

  String captainId(int inningsNumber, {required bool batting}) {
    bool teamABatsFirst =
        (toss.wonBy == teamAName && toss.decision == 'bat') ||
        (toss.wonBy == teamBName && toss.decision == 'bowl');
    if (inningsNumber == 1 || inningsNumber == 4) {
      if (batting) return teamABatsFirst ? teamACaptain : teamBCaptain;
      return teamABatsFirst ? teamBCaptain : teamACaptain;
    } else {
      if (batting) return teamABatsFirst ? teamBCaptain : teamACaptain;
      return teamABatsFirst ? teamACaptain : teamBCaptain;
    }
  }
}
