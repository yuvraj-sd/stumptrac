import 'dart:async';
import 'package:flutter/material.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/services/firestore_service.dart';

/// Represents a single ball event for undo functionality
class BallEvent {
  final int runsScored;
  final bool isWide;
  final bool isNoBall;
  final bool isWicket;
  final bool isBye;
  final bool isLegBye;
  final String? dismissedPlayerId;
  final String strikerId;
  final String? nonStrikerId;
  final String bowlerId;
  final String? lastBowlerId;
  final Innings inningsSnapshot;
  final int currentInnings;

  BallEvent({
    required this.runsScored,
    this.isWide = false,
    this.isNoBall = false,
    this.isWicket = false,
    this.isBye = false,
    this.isLegBye = false,
    this.dismissedPlayerId,
    required this.strikerId,
    this.nonStrikerId,
    required this.bowlerId,
    this.lastBowlerId,
    required this.inningsSnapshot,
    required this.currentInnings,
  });
}

class ScoringProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  CricketMatch? _match;
  String? _matchId;
  int _currentInnings = 1;
  bool _isMatchEnded = false;
  bool _isTieReadyForSuperOver = false;
  bool _isInningsBreak = false; // Flag for innings break
  bool _isSuperOverBreak = false; // Flag for super over break (between Inning 3 & 4)
  
  bool _isSyncing = false;
  bool _needsSync = false; // Tracks trailing edge updates during active writes

  // Active entity pointers
  String? _strikerId;
  String? _nonStrikerId;
  String? _bowlerId;
  String? _lastBowlerId; // Track the bowler from the immediately preceding over
  bool _allowSingleBatterMode = false; // Gully cricket mode
  bool _isFreeHit = false; // Free hit flag (true after no-ball)

  // Current over tracking
  int _ballsInCurrentOver = 0;
  int _runsInCurrentOver = 0;

  // Undo stack
  final List<BallEvent> _undoStack = [];
  Timer? _liveStatusTimer;

  // ─── Getters ───
  CricketMatch? get match => _match;
  String? get matchId => _matchId;
  int get currentInnings => _currentInnings;
  bool get isMatchEnded => _isMatchEnded;
  bool get isTieReadyForSuperOver => _isTieReadyForSuperOver;
  bool get isInningsBreak => _isInningsBreak; // Getter for innings break
  bool get isSuperOverBreak => _isSuperOverBreak; // Getter for super over break
  bool get isSyncing => _isSyncing;
  String? get strikerId => _strikerId;
  String? get nonStrikerId => _nonStrikerId;
  String? get bowlerId => _bowlerId;
  int get ballsInCurrentOver => _ballsInCurrentOver;
  bool get canUndo => _undoStack.isNotEmpty;
  String? get lastBowlerId => _lastBowlerId; // Getter for last bowler ID
  bool get allowSingleBatterMode => _allowSingleBatterMode;
  bool get isFreeHit => _isFreeHit; // Getter for free hit flag

  Innings get currentInningsData {
    if (_currentInnings == 1) return _match!.innings1;
    if (_currentInnings == 2) return _match!.innings2;
    if (_currentInnings == 3) return _match!.superOver!.innings1;
    return _match!.superOver!.innings2;
  }

  int get totalOvers => _match?.configRules.totalOvers ?? 20;
  int get maxOversPerBowler => _match?.configRules.maxOversPerBowler ?? 4;

  // Recent deliveries timeline (grouped into overs, most recent last).
  List<List<String>> get recentDeliveriesGrouped {
    if (_undoStack.isEmpty) return [];
    final events = _undoStack.reversed.take(24).toList().reversed.toList();

    final List<List<String>> groups = [];
    List<String> currentGroup = [];
    int legalDeliveryCount = 0;

    for (final event in events) {
      final code = () {
        if (event.isWicket) return 'W';
        if (event.isWide) return event.runsScored > 0 ? 'wd+${event.runsScored}' : 'wd';
        if (event.isNoBall) return event.runsScored > 0 ? 'nb+${event.runsScored}' : 'nb';
        if (event.isBye) return 'B${event.runsScored}';
        if (event.isLegBye) return 'LB${event.runsScored}';
        return event.runsScored.toString();
      }();

      currentGroup.add(code);
      if (!event.isWide && !event.isNoBall) {
        legalDeliveryCount += 1;
      }

      if (legalDeliveryCount >= 6) {
        groups.add(List<String>.from(currentGroup));
        currentGroup = [];
        legalDeliveryCount = 0;
      }
    }

    if (currentGroup.isNotEmpty) {
      groups.add(currentGroup);
    }

    if (groups.length > 2) {
      return groups.sublist(groups.length - 2);
    }
    return groups;
  }

  BattingEntry? get strikerEntry {
    if (_strikerId == null) return null;
    try {
      return currentInningsData.battingScorecard
          .firstWhere((e) => e.playerId == _strikerId);
    } catch (_) {
      return null;
    }
  }

  BattingEntry? get nonStrikerEntry {
    if (_nonStrikerId == null) return null;
    try {
      return currentInningsData.battingScorecard
          .firstWhere((e) => e.playerId == _nonStrikerId);
    } catch (_) {
      return null;
    }
  }

  BowlingEntry? get bowlerEntry {
    if (_bowlerId == null) return null;
    try {
      return currentInningsData.bowlingScorecard
          .firstWhere((e) => e.playerId == _bowlerId);
    } catch (_) {
      return null;
    }
  }

  // ─── Initialize ───
  void initMatch(CricketMatch match, String matchId) {
    _match = match;
    _matchId = matchId;
    _currentInnings = 1;
    _isMatchEnded = false;
    _undoStack.clear();
    _ballsInCurrentOver = 0;
    _runsInCurrentOver = 0;
    _allowSingleBatterMode = false;

    // Check if innings 1 is already in progress
    if (match.innings1.totalBallsBowled > 0) {
      _restoreInningsState();
    }

    // Check if we should be on innings 2
    if (_isInningsComplete(match.innings1)) {
      _currentInnings = 2;
      if (match.innings2.totalBallsBowled > 0) {
        _restoreInningsState();
      }
    }

    notifyListeners();
  }

  void setLiveBallStatus(String status) {
    if (_match == null) return;
    _match!.liveBallStatus = status;
    notifyListeners();
    _syncToFirestore();

    _liveStatusTimer?.cancel();
    _liveStatusTimer = Timer(const Duration(seconds: 4), () {
      if (_match != null && _match!.liveBallStatus != 'BALL') {
        _match!.liveBallStatus = 'BALL';
        notifyListeners();
        _syncToFirestore();
      }
    });
  }

  void _restoreInningsState() {
    final innings = currentInningsData;
    _ballsInCurrentOver = innings.totalBallsBowled % 6;

    final activeBatsmen = innings.battingScorecard
        .where((b) => b.dismissalStatus == 'Not Out' || b.dismissalStatus == 'Batting')
        .toList();
    if (activeBatsmen.length >= 2) {
      _strikerId = activeBatsmen[0].playerId;
      _nonStrikerId = activeBatsmen[1].playerId;
    } else if (activeBatsmen.length == 1) {
      _strikerId = activeBatsmen[0].playerId;
      _nonStrikerId = null;
      _allowSingleBatterMode = true;
    }

    if (innings.bowlingScorecard.isNotEmpty) {
      _bowlerId = innings.bowlingScorecard.last.playerId;
      if (innings.bowlingScorecard.last.ballsBowled % 6 == 0 && innings.bowlingScorecard.last.ballsBowled > 0) {
        _lastBowlerId = _bowlerId;
        _bowlerId = null;
        _ballsInCurrentOver = 0;
      }
    }
  }

  bool _isInningsComplete(Innings innings) {
    if (_match == null) return false;
    final isSuperOver = _currentInnings >= 3;
    final totalBalls = isSuperOver ? 6 : _match!.configRules.totalOvers * 6;
    final maxWickets = isSuperOver ? 2 : _match!.battingSquad(_currentInnings).length - 1;
    
    if (_allowSingleBatterMode) {
      final realMaxWickets = isSuperOver ? 2 : _match!.battingSquad(_currentInnings).length;
      return innings.totalBallsBowled >= totalBalls || innings.totalWickets >= realMaxWickets;
    }

    return innings.totalBallsBowled >= totalBalls ||
        innings.totalWickets >= maxWickets;
  }

  // Flag the UI to prompt whether the last batter should continue solo
  bool _singleBatterChoicePending = false;
  bool get isSingleBatterChoicePending => _singleBatterChoicePending;

  /// Resolve user's decision whether to allow single batter continuation.
  Future<void> resolveSingleBatterChoice(bool continueSolo) async {
    _singleBatterChoicePending = false;
    if (continueSolo) {
      _allowSingleBatterMode = true;
      _nonStrikerId = null;
      notifyListeners();
      await _syncToFirestore();
      return;
    }

    // User chose not to continue solo - treat as innings end
    final innings = currentInningsData;
    for (var b in innings.battingScorecard) {
      if (b.dismissalStatus == 'Batting') b.dismissalStatus = 'Not Out';
    }

    if (_currentInnings == 1) {
      _isInningsBreak = true;
      _match!.innings2.target = innings.totalRuns + 1;
      _resetPointers();
      notifyListeners();
      await _syncToFirestore();
      return;
    }

    // For other innings, fall back to normal completion
    await _completeMatch();
    notifyListeners();
  }

  // ─── Set Initial Players ───
  Future<void> setOpeners(String striker, String nonStriker) async {
    _strikerId = striker;
    _nonStrikerId = nonStriker;
    _allowSingleBatterMode = false;

    final innings = currentInningsData;
    if (!innings.battingScorecard.any((e) => e.playerId == striker)) {
      innings.battingScorecard.add(BattingEntry(playerId: striker, dismissalStatus: 'Batting'));
    }
    if (!innings.battingScorecard.any((e) => e.playerId == nonStriker)) {
      innings.battingScorecard.add(BattingEntry(playerId: nonStriker, dismissalStatus: 'Batting'));
    }
    notifyListeners();
    await _syncToFirestore();
  }

  Future<void> setBowler(String bowlerId) async {
    _bowlerId = bowlerId;

    final innings = currentInningsData;
    if (!innings.bowlingScorecard.any((e) => e.playerId == bowlerId)) {
      innings.bowlingScorecard.add(BowlingEntry(playerId: bowlerId));
    }
    _ballsInCurrentOver = 0;
    _runsInCurrentOver = 0;
    notifyListeners();
    await _syncToFirestore();
  }

  Innings _deepCopyInnings(Innings innings) {
    return Innings.fromMap(innings.toMap());
  }

  // ─── Score Runs ───
  Future<void> scoreRuns(int runs) async {
    if (_match == null || _strikerId == null || (_nonStrikerId == null && !_allowSingleBatterMode) || _bowlerId == null) return;

    _undoStack.add(BallEvent(
      runsScored: runs,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final batsman = innings.battingScorecard.firstWhere((e) => e.playerId == _strikerId);
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);

    batsman.runs += runs;
    batsman.balls += 1;
    if (runs == 4) batsman.fours += 1;
    if (runs == 6) batsman.sixes += 1;

    bowler.ballsBowled += 1;
    bowler.runsConceded += runs;
    if (runs == 0) bowler.dotBalls += 1;

    innings.totalRuns += runs;
    innings.totalBallsBowled += 1;

    _ballsInCurrentOver += 1;
    _runsInCurrentOver += runs;

    if (!_allowSingleBatterMode && runs % 2 == 1) {
      swapStrike();
    }

    if (_ballsInCurrentOver >= 6) {
      _handleOverEnd();
    }

    // Clear free hit flag after legal delivery
    _isFreeHit = false;

    setLiveBallStatus(runs == 4 ? 'FOUR!' : (runs == 6 ? 'SIX!' : '$runs RUN${runs == 1 ? '' : 'S'}'));

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Wide ───
  Future<void> scoreWide({int extraRuns = 0}) async {
    if (_match == null || _strikerId == null || _bowlerId == null) return;

    _undoStack.add(BallEvent(
      runsScored: extraRuns,
      isWide: true,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);
    final wideValue = _match!.configRules.wideValue;
    final totalWides = wideValue + extraRuns;

    innings.totalRuns += totalWides;
    innings.extras.wides += totalWides;
    bowler.runsConceded += totalWides;

    // Strike change should consider the total wide runs (including automatic wide),
    // not only the additional runs the batsmen ran.
    if (!_allowSingleBatterMode && totalWides % 2 == 1) {
      swapStrike();
    }

    // Clear free hit flag after legal delivery
    _isFreeHit = false;

    setLiveBallStatus(extraRuns > 0 ? 'WD + $extraRuns' : 'WIDE');

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── No Ball ───
  Future<void> scoreNoBall({int batRuns = 0}) async {
    if (_match == null || _strikerId == null || _bowlerId == null) return;

    _undoStack.add(BallEvent(
      runsScored: batRuns,
      isNoBall: true,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);
    final batsman = innings.battingScorecard.firstWhere((e) => e.playerId == _strikerId!);
    final noBallValue = _match!.configRules.noballValue;

    innings.totalRuns += noBallValue + batRuns;
    innings.extras.noballs += noBallValue;
    bowler.runsConceded += noBallValue + batRuns;

    // No-ball is not a legal delivery — do NOT increment batsman's ball count
    if (batRuns > 0) {
      batsman.runs += batRuns;
      if (batRuns == 4) batsman.fours += 1;
      if (batRuns == 6) batsman.sixes += 1;
    }

    if (!_allowSingleBatterMode && batRuns % 2 == 1) {
      swapStrike();
    }

    // Set free hit flag for next delivery
    _isFreeHit = true;

    setLiveBallStatus(batRuns > 0 ? 'NB + $batRuns' : 'NO BALL');

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Wicket ───
  Future<void> scoreWicket(String dismissalStatus, {int runs = 0, String? dismissalType, String? bowlerName, String? fielderId, String? fielderName, String? dismissalText}) async {
    if (_match == null || _strikerId == null || _bowlerId == null) return;

    // During a free hit, only "Run Out" and "Stumping" are valid dismissals
    if (_isFreeHit && dismissalType != null) {
      if (dismissalType != 'Run Out' && dismissalType != 'Stumping') {
        debugPrint('Invalid dismissal during free hit: $dismissalType');
        return;
      }
    }

    final dismissedId = _strikerId!;

    _undoStack.add(BallEvent(
      runsScored: runs,
      isWicket: true,
      dismissedPlayerId: dismissedId,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final batsman = innings.battingScorecard.firstWhere((e) => e.playerId == dismissedId);
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);

    batsman.balls += 1;
    batsman.dismissalStatus = dismissalStatus;
    batsman.dismissalType = dismissalType;
    batsman.bowlerId = _bowlerId;
    batsman.bowlerName = bowlerName;
    batsman.fielderId = fielderId;
    batsman.fielderName = fielderName;
    batsman.dismissalText = dismissalText;

    if (runs > 0) {
      batsman.runs += runs;
      bowler.runsConceded += runs;
      innings.totalRuns += runs;
    }

    bowler.ballsBowled += 1;
    bowler.wickets += 1;
    if (runs == 0) bowler.dotBalls += 1;

    innings.totalWickets += 1;
    innings.totalBallsBowled += 1;

    innings.fallOfWickets.add(
      '${innings.totalRuns}-${innings.totalWickets} ($dismissedId, ${innings.oversDisplay} ov)',
    );

    _ballsInCurrentOver += 1;
    _runsInCurrentOver += runs;

    _strikerId = null;

    if (!_allowSingleBatterMode && runs % 2 == 1 && _nonStrikerId != null) {
      swapStrike();
    }

    if (_ballsInCurrentOver >= 6) {
      _handleOverEnd();
    }

    // Clear free hit flag after any delivery (including wicket)
    _isFreeHit = false;

    setLiveBallStatus('WICKET!');

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Byes ───
  Future<void> scoreBye(int runs) async {
    if (_match == null || _strikerId == null || _bowlerId == null) return;

    _undoStack.add(BallEvent(
      runsScored: runs,
      isBye: true,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);
    // final batsman = innings.battingScorecard.firstWhere((e) => e.playerId == _strikerId!);

    innings.totalRuns += runs;
    innings.extras.byes += runs;
    innings.totalBallsBowled += 1;
    bowler.ballsBowled += 1;

    _ballsInCurrentOver += 1;

    if (!_allowSingleBatterMode && runs % 2 == 1) {
      swapStrike();
    }

    if (_ballsInCurrentOver >= 6) {
      _handleOverEnd();
    }

    // Clear free hit flag after legal delivery
    _isFreeHit = false;

    setLiveBallStatus('BYE${runs > 1 ? 'S' : ''} + $runs');

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Leg Byes ───
  Future<void> scoreLegBye(int runs) async {
    if (_match == null || _strikerId == null || _bowlerId == null) return;

    _undoStack.add(BallEvent(
      runsScored: runs,
      isLegBye: true,
      strikerId: _strikerId!,
      nonStrikerId: _nonStrikerId,
      bowlerId: _bowlerId!,
      lastBowlerId: _lastBowlerId,
      inningsSnapshot: _deepCopyInnings(currentInningsData),
      currentInnings: _currentInnings,
    ));

    final innings = currentInningsData;
    final bowler = innings.bowlingScorecard.firstWhere((e) => e.playerId == _bowlerId);
    // final batsman = innings.battingScorecard.firstWhere((e) => e.playerId == _strikerId!);

    innings.totalRuns += runs;
    innings.extras.legbyes += runs;
    innings.totalBallsBowled += 1;
    bowler.ballsBowled += 1;

    _ballsInCurrentOver += 1;

    if (!_allowSingleBatterMode && runs % 2 == 1) {
      swapStrike();
    }

    if (_ballsInCurrentOver >= 6) {
      _handleOverEnd();
    }

    // Clear free hit flag after legal delivery
    _isFreeHit = false;

    setLiveBallStatus('LEG BYE${runs > 1 ? 'S' : ''} + $runs');

    await _checkInningsEnd();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Select New Batsman (after wicket) ───
  Future<void> selectNewBatsman(String playerId) async {
    _strikerId = playerId;
    final innings = currentInningsData;
    if (!innings.battingScorecard.any((e) => e.playerId == playerId)) {
      innings.battingScorecard.add(BattingEntry(playerId: playerId, dismissalStatus: 'Batting'));
    } else {
      innings.battingScorecard
          .firstWhere((e) => e.playerId == playerId)
          .dismissalStatus = 'Batting';
    }
    notifyListeners();
    await _syncToFirestore();
  }

  void toggleSingleBatterMode(bool allow) {
    _allowSingleBatterMode = allow;
    if (allow) {
      _nonStrikerId = null;
    }
    notifyListeners();
    _syncToFirestore();
  }

  void swapStrike() {
    if (_nonStrikerId == null) return;
    final temp = _strikerId;
    _strikerId = _nonStrikerId;
    _nonStrikerId = temp;
  }

  void _handleOverEnd() {
    if (_runsInCurrentOver == 0) {
      final bowler = currentInningsData.bowlingScorecard
          .firstWhere((e) => e.playerId == _bowlerId);
      bowler.maidens += 1;
    }

    if (!_allowSingleBatterMode) {
      swapStrike();
    }
    _ballsInCurrentOver = 0;
    _runsInCurrentOver = 0;
    _lastBowlerId = _bowlerId;
    _bowlerId = null;
  }

  Future<void> _checkInningsEnd() async {
    if (_match == null) return;

    final innings = currentInningsData;
    final isSuperOver = _currentInnings >= 3;
    final totalBalls = isSuperOver ? 6 : _match!.configRules.totalOvers * 6;
    final maxWickets = isSuperOver ? 2 : _match!.battingSquad(_currentInnings).length - 1;

    // If team is down to one remaining batter and single-batter mode is not allowed yet:
    // - In Innings 2, auto-enable single batter mode with the last batter as striker
    // - In other innings, prompt the user to decide
    final battingSquadLen = _match!.battingSquad(_currentInnings).length;
    if (battingSquadLen > 0 && innings.totalWickets >= battingSquadLen - 1 && !_allowSingleBatterMode) {
      if (_currentInnings == 2) {
        // Auto-enable single batter mode in Innings 2
        _allowSingleBatterMode = true;
        
        // Find the last remaining batter (who should be striker after the wicket)
        final remaining = innings.battingScorecard
            .where((b) => b.dismissalStatus == 'Batting' || b.dismissalStatus == 'Not Out')
            .toList();
        
        if (remaining.isNotEmpty) {
          _strikerId = remaining.first.playerId;
        }
        _nonStrikerId = null;
        notifyListeners();
        await _syncToFirestore();
      } else {
        // For Innings 1, 3, 4: prompt the user
        _singleBatterChoicePending = true;
        notifyListeners();
        return;
      }
    }

    bool inningsOver = innings.totalBallsBowled >= totalBalls ||
        (innings.totalWickets >= maxWickets && !_allowSingleBatterMode);

    if (_allowSingleBatterMode && innings.totalWickets >= _match!.battingSquad(_currentInnings).length) {
      inningsOver = true;
    }

    if ((_currentInnings == 2 || _currentInnings == 4) && innings.target != null) {
      if (innings.totalRuns >= innings.target!) {
        inningsOver = true;
      }
    }

    if (inningsOver) {
      for (var b in innings.battingScorecard) {
        if (b.dismissalStatus == 'Batting') {
          b.dismissalStatus = 'Not Out';
        }
      }

      if (_currentInnings == 1) {
        _isInningsBreak = true; // Pause game state
        _match!.innings2.target = innings.totalRuns + 1;
        _resetPointers();
      } else if (_currentInnings == 2) {
        if (innings.totalRuns == (innings.target! - 1)) {
          _isTieReadyForSuperOver = true;
          notifyListeners();
          return;
        } else {
          await _completeMatch();
        }
      } else if (_currentInnings == 3) {
        // Set super over break flag for 4-5 second pause
        _isSuperOverBreak = true;
        _match!.superOver!.innings2.target = innings.totalRuns + 1;
        _resetPointers();
      } else if (_currentInnings == 4) {
        await _completeMatch();
      }
    }
  }

  Future<void> startNextInnings() async {
    if (_match == null) return;
    _isInningsBreak = false;
    _allowSingleBatterMode = false;
    _currentInnings = 2;
    _resetPointers();
    notifyListeners();
    await _syncToFirestore();
  }

  /// Start Super Over Inning 4 after the break pause
  Future<void> startSuperOverInning4() async {
    if (_match == null) return;
    _isSuperOverBreak = false;
    _allowSingleBatterMode = false;
    _currentInnings = 4;
    _resetPointers();
    notifyListeners();
    await _syncToFirestore();
  }

  void _resetPointers() {
    _strikerId = null;
    _nonStrikerId = null;
    _bowlerId = null;
    _lastBowlerId = null;
    _ballsInCurrentOver = 0;
    _runsInCurrentOver = 0;
    _undoStack.clear();
  }

  Future<void> _completeMatch() async {
    _isMatchEnded = true;
    _match!.matchStatus = 'completed';
    await _firestoreService.completeMatch(_matchId!);
  }

  Future<void> setIncompleteMatchState() async {
    if (_match == null || _matchId == null) return;
    _isMatchEnded = true;
    _match!.matchStatus = 'incomplete';
    notifyListeners();
    await _syncToFirestore();
  }

  Future<void> startSuperOver() async {
    if (_match == null) return;
    _isTieReadyForSuperOver = false;
    _allowSingleBatterMode = false;
    _match!.superOver = SuperOver(innings1: Innings(), innings2: Innings());
    _currentInnings = 3;
    _resetPointers();
    notifyListeners();
    await _syncToFirestore();
  }

  Future<void> declineSuperOver() async {
    if (_match == null) return;
    _isTieReadyForSuperOver = false;
    await _completeMatch();
    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Undo ───
  Future<void> undo() async {
    if (_undoStack.isEmpty || _match == null) return;

    final lastEvent = _undoStack.removeLast();

    if (lastEvent.currentInnings == 1) {
      _match!.innings1 = lastEvent.inningsSnapshot;
    } else if (lastEvent.currentInnings == 2) {
      _match!.innings2 = lastEvent.inningsSnapshot;
    } else if (lastEvent.currentInnings == 3) {
      _match!.superOver!.innings1 = lastEvent.inningsSnapshot;
    } else if (lastEvent.currentInnings == 4) {
      _match!.superOver!.innings2 = lastEvent.inningsSnapshot;
    }

    _currentInnings = lastEvent.currentInnings;
    _strikerId = lastEvent.strikerId;
    _nonStrikerId = lastEvent.nonStrikerId;
    _bowlerId = lastEvent.bowlerId;
    _lastBowlerId = lastEvent.lastBowlerId;
    _isMatchEnded = false;

    _allowSingleBatterMode = (_nonStrikerId == null && _strikerId != null);

    // Clear free hit flag on undo
    _isFreeHit = false;

    _ballsInCurrentOver = currentInningsData.totalBallsBowled % 6;
    _runsInCurrentOver = 0; 

    notifyListeners();
    await _syncToFirestore();
  }

  // ─── Optimized Non-Blocking Sync with Sequential Processing Loop ───
  Future<void> _syncToFirestore() async {
    if (_match == null || _matchId == null) return;

    if (_isSyncing) {
      _needsSync = true;
      return;
    }

    _isSyncing = true;
    _needsSync = false;

    try {
      await _firestoreService.updateMatch(_matchId!, _match!.toMap());
    } catch (e) {
      debugPrint('Sync error: $e');
    }

    _isSyncing = false;

    if (_needsSync) {
      await _syncToFirestore();
    }
  }

  // ─── Get remaining batsmen ───
  List<String> getRemainingBatsmen() {
    if (_match == null) return [];
    final squad = _match!.battingSquad(_currentInnings);
    final innings = currentInningsData;
    final dismissedOrBatting = innings.battingScorecard
        .where((b) => b.dismissalStatus != 'Yet to Bat')
        .map((b) => b.playerId)
        .toSet();

    return squad.where((id) => !dismissedOrBatting.contains(id)).toList();
  }

  // ─── Get available bowlers ───
  List<String> getAvailableBowlers() {
    if (_match == null) return [];
    final squad = _match!.bowlingSquad(_currentInnings);
    final innings = currentInningsData;
    final maxBalls = _currentInnings >= 3 ? 6 : _match!.configRules.maxOversPerBowler * 6;

    return squad.where((id) {
      if (id == _lastBowlerId) return false; // Exclude the last bowler
      if (id == _bowlerId) return false;

      final entry = innings.bowlingScorecard
          .where((b) => b.playerId == id)
          .toList();
      if (entry.isEmpty) return true;
      return entry.first.ballsBowled < maxBalls;
    }).toList();
  }

  bool get needsBowler => _bowlerId == null && !_isMatchEnded && !_isInningsBreak;
  bool get needsNewBatsman => _strikerId == null && !_isMatchEnded && !_isInningsBreak && !(_allowSingleBatterMode && currentInningsData.totalWickets >= _match!.battingSquad(_currentInnings).length - 1);
  bool get needsOpeners =>
      _strikerId == null && _nonStrikerId == null && currentInningsData.totalBallsBowled == 0 && !_isInningsBreak;
}