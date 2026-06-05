import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Unified package imports to match main.dart exactly
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/scoring_provider.dart';
import 'package:stumptrac/services/firestore_service.dart';

class LiveScorerConsole extends StatefulWidget {
  final String matchId;

  const LiveScorerConsole({super.key, required this.matchId});

  @override
  State<LiveScorerConsole> createState() => _LiveScorerConsoleState();
}

class _LiveScorerConsoleState extends State<LiveScorerConsole> {
  final FirestoreService _firestoreService = FirestoreService();
  bool _isSyncing = true;
  bool _isSheetActive = false;
  String? _syncWarningMessage;

  @override
  void initState() {
    super.initState();
    _loadMatch();
  }

  Future<void> _loadMatch() async {
    if (!mounted) return;
    setState(() {
      _isSyncing = true;
      _syncWarningMessage = null;
    });

    try {
      // Set a strict 4-second timeout to prevent endless background spinning
      final match = await _firestoreService
          .matchStream(widget.matchId)
          .first
          .timeout(const Duration(seconds: 4));

      if (!mounted) return;

      final scoring = context.read<ScoringProvider>();
      scoring.initMatch(match, widget.matchId);

      setState(() {
        _syncWarningMessage = null;
      });

      // Safely schedule initial setup check after frame render
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkInitialSelections();
      });
    } catch (e) {
      debugPrint("Sync failure or timeout: $e");
      if (mounted) {
        setState(() {
          _syncWarningMessage = "Working offline. Tap to reconnect sync.";
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSyncing = false;
        });
      }
    }
  }

  // Prevents multiple sheets from stacking or colliding simultaneously
  Future<void> _safeShowModal(Future<void> Function() presentationFn) async {
    if (_isSheetActive || !mounted) return;
    _isSheetActive = true;
    await presentationFn();
    _isSheetActive = false;
  }

  void _checkInitialSelections() {
    final scoring = context.read<ScoringProvider>();
    if (scoring.match == null) return;

    // Don't show any prompts during tie screen
    if (scoring.isTieReadyForSuperOver) return;

    if (scoring.needsOpeners) {
      _safeShowModal(() => _showOpenerSelection());
    } else if (scoring.needsBowler) {
      _safeShowModal(() => _showBowlerSelection());
    }
  }

  void _postBallCheck(ScoringProvider scoring) {
    // Check if we need both a new batsman AND a new bowler (e.g., wicket on last ball of over)
    if (scoring.needsNewBatsman && scoring.needsBowler && !scoring.isMatchEnded) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) {
          _safeShowModal(() => _showNewBatsmanSelection(scoring, context.read<PlayerProvider>()));
        }
      });
      // Schedule bowler selection after batsman selection completes
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _safeShowModal(() => _showBowlerSelection());
        }
      });
    } else if (scoring.needsNewBatsman && !scoring.isMatchEnded) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) {
          _safeShowModal(() => _showNewBatsmanSelection(scoring, context.read<PlayerProvider>()));
        }
      });
    } else if (scoring.needsBowler && !scoring.isMatchEnded) {
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) {
          _safeShowModal(() => _showBowlerSelection());
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<ScoringProvider, PlayerProvider>(
      builder: (context, scoring, playerProvider, _) {
        final hasMatch = scoring.match != null;

        // If innings break happened, show mandatory overlay to start next innings
        if (hasMatch && scoring.isInningsBreak) {
          // non-dismissible overlay that leads into opener+bowler selection
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _safeShowModal(() => _showInningsBreakOverlay(scoring, playerProvider));
          });
        }

        // If super over break happened, show pause screen before Inning 4
        if (hasMatch && scoring.isSuperOverBreak) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _safeShowModal(() => _showSuperOverBreakOverlay(scoring, playerProvider));
          });
        }

        // If single-batter choice pending, prompt user
        if (hasMatch && scoring.isSingleBatterChoicePending) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _safeShowModal(() => _showSingleBatterChoice(scoring, playerProvider));
          });
        }

        if (hasMatch && scoring.isMatchEnded) {
          return _buildMatchEndedScreen(scoring, playerProvider);
        }

        if (hasMatch && scoring.isTieReadyForSuperOver) {
          return _buildTieScreen(scoring, playerProvider);
        }

        return DefaultTabController(
          length: 2,
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) async {
              if (didPop) return;
              _showEndMatchDialog(scoring);
            },
            child: Scaffold(
              backgroundColor: AppTheme.scaffoldBg,
              appBar: AppBar(
                backgroundColor: AppTheme.scaffoldBg,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite),
                  onPressed: () => _showEndMatchDialog(scoring),
                ),
                title: Text(
                  hasMatch ? 'Innings ${scoring.currentInnings}' : 'Live Console',
                  style: const TextStyle(color: AppTheme.textWhite, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                actions: [
                  if (hasMatch && scoring.canUndo)
                    IconButton(
                      icon: const Icon(Icons.undo, color: AppTheme.amberOrange),
                      onPressed: () => scoring.undo(),
                      tooltip: 'Undo Last Ball',
                    ),
                ],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(48 + 4),
                  child: Column(
                    children: [
                      if (_isSyncing)
                        const LinearProgressIndicator(
                          backgroundColor: AppTheme.scaffoldBg,
                          valueColor: AlwaysStoppedAnimation<Color>(AppTheme.neonGreen),
                        ),
                      TabBar(
                        labelColor: AppTheme.neonGreen,
                        unselectedLabelColor: AppTheme.textGrey,
                        indicatorColor: AppTheme.neonGreen,
                        tabs: const [
                          Tab(text: 'Live Console'),
                          Tab(text: 'Full Scorecard'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              body: SafeArea(
                child: TabBarView(
                  children: [
                    // Tab 1: Live Console
                    Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // ─── Dynamic Warning Alert Banner ───
                                if (_syncWarningMessage != null) _buildSyncWarningBanner(),

                                // ─── Live Momentum Banner ───
                                if (hasMatch) _buildLiveMomentumBanner(scoring),

                                // ─── Status Header Scorecard ───
                                _buildStatusHeader(scoring, playerProvider),

                                // ─── Active Entity Trackers ───
                                _buildEntityTrackers(scoring, playerProvider),

                                // ─── Recent Deliveries Timeline (last 2 overs) ───
                                if (hasMatch) _buildRecentDeliveriesTimeline(scoring),
                              ],
                            ),
                          ),
                        ),

                        // ─── Numeric Keypad Grid (fixed at bottom) ───
                        _buildKeypad(scoring, playerProvider),
                        const SizedBox(height: 16),
                      ],
                    ),
                    
                    // Tab 2: Full Scorecard
                    SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _buildLiveScorecard(scoring, playerProvider),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSyncWarningBanner() {
    return InkWell(
      onTap: _loadMatch,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        color: AppTheme.amberOrange.withValues(alpha: 0.15),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, color: AppTheme.amberOrange, size: 16),
            const SizedBox(width: 8),
            Text(
              _syncWarningMessage!,
              style: const TextStyle(color: AppTheme.amberOrange, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.refresh, color: AppTheme.amberOrange, size: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _showEndMatchDialog(ScoringProvider scoring) async {
    String inputText = '';
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.cardBg,
            title: const Text('Caution', style: TextStyle(color: AppTheme.crimsonRed, fontWeight: FontWeight.w800)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "You can't leave scoring the match, or it will end the match abruptly. You can't resume scoring in the match later.",
                  style: TextStyle(color: AppTheme.textWhite, fontSize: 14),
                ),
                const SizedBox(height: 16),
                TextField(
                  onChanged: (v) => setDialogState(() => inputText = v.trim()),
                  style: const TextStyle(color: AppTheme.textWhite),
                  decoration: const InputDecoration(
                    hintText: 'END',
                    hintStyle: TextStyle(color: AppTheme.textDarkGrey),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: AppTheme.textGrey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonRed),
                onPressed: inputText == 'END' ? () async {
                  // Save as incomplete rather than deleting — provider will persist with timestamp
                  await scoring.setIncompleteMatchState();
                  if (mounted) {
                    Navigator.pop(ctx);
                    Navigator.pop(context);
                  }
                } : null,
                child: const Text('END MATCH', style: TextStyle(color: AppTheme.textWhite)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showInningsBreakOverlay(ScoringProvider scoring, PlayerProvider pp) {
    final innings = scoring.currentInningsData;
    final target = scoring.match!.innings2.target;
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Innings 1 Over!', style: TextStyle(color: AppTheme.neonGreen, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${scoring.match!.battingTeamName(1)} scored ${innings.totalRuns}/${innings.totalWickets}', style: const TextStyle(color: AppTheme.textWhite)),
            const SizedBox(height: 8),
            Text('Target: ${target ?? (innings.totalRuns + 1)}', style: const TextStyle(color: AppTheme.neonGreen, fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await scoring.startNextInnings();
              // Immediately require opener and bowler selection
              await _safeShowModal(() => _showStartSecondInningsDialog());
            },
            child: const Text('OK / Start 2nd Innings'),
          ),
        ],
      ),
    );
  }

  /// Shows 4-5 second pause screen between Super Over Inning 3 and Inning 4
  Future<void> _showSuperOverBreakOverlay(ScoringProvider scoring, PlayerProvider pp) {
    final innings = scoring.currentInningsData;
    final target = scoring.match!.superOver!.innings2.target;
    
    // Auto-dismiss after 4 seconds and start Inning 4
    Future.delayed(const Duration(seconds: 4), () async {
      if (mounted) {
        Navigator.of(context).pop();
        await scoring.startSuperOverInning4();
        // Show the opener and bowler selection for Inning 4
        await _safeShowModal(() => _showStartSecondInningsDialog());
      }
    });

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Super Over: Inning 1 Done!', style: TextStyle(color: AppTheme.electricCyan, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${scoring.match!.battingTeamName(3)} scored ${innings.totalRuns}/${innings.totalWickets}', style: const TextStyle(color: AppTheme.textWhite)),
            const SizedBox(height: 8),
            Text('Target: ${target ?? (innings.totalRuns + 1)}', style: const TextStyle(color: AppTheme.electricCyan, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            const Text('Starting Inning 2...', style: TextStyle(color: AppTheme.textGrey, fontSize: 12, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }

  Future<void> _showSingleBatterChoice(ScoringProvider scoring, PlayerProvider pp) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Last Batter Standing', style: TextStyle(color: AppTheme.amberOrange, fontWeight: FontWeight.w800)),
        content: const Text('Does the single batter want to continue without a non-striker?'),
        actions: [
          TextButton(onPressed: () { Navigator.pop(ctx); scoring.resolveSingleBatterChoice(false); }, child: const Text('No')),
          ElevatedButton(onPressed: () { Navigator.pop(ctx); scoring.resolveSingleBatterChoice(true); }, child: const Text('Yes')),
        ],
      ),
    );
  }

  Future<void> _showStartSecondInningsDialog() async {
    // Simply call the unified initialization dialog
    await _showInningsInitializationDialog();
  }

  Widget _buildRecentDeliveriesTimeline(ScoringProvider scoring) {
    final groups = scoring.recentDeliveriesGrouped;
    if (groups.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 88,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.surfaceBg),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: groups.asMap().entries.map((entry) {
            final overIndex = entry.key;
            final over = entry.value;
            final isCompleteOver = over.where((code) => !code.startsWith('wd') && !code.startsWith('nb')).length == 6;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ...over.map(_buildTimelineBall),
                if (isCompleteOver) _buildOverBoundaryMarker(),
                if (overIndex < groups.length - 1) const SizedBox(width: 10),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildTimelineBall(String code) {
    Color bg = AppTheme.surfaceBg;
    Color fg = AppTheme.textWhite;
    if (code == 'W') {
      bg = AppTheme.crimsonRed;
      fg = Colors.white;
    } else if (code == '6') {
      bg = AppTheme.neonGreen;
      fg = AppTheme.textDarkGrey;
    } else if (code == '4') {
      bg = AppTheme.amberOrange;
      fg = Colors.white;
    } else if (code.startsWith('wd') || code.startsWith('nb') || code.startsWith('B') || code.startsWith('LB')) {
      bg = AppTheme.electricCyan;
      fg = Colors.white;
    }

    return Container(
      width: 42,
      height: 42,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Center(
        child: Text(
          code,
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildOverBoundaryMarker() {
    return Container(
      width: 18,
      alignment: Alignment.center,
      child: Container(
        width: 2,
        height: 44,
        decoration: BoxDecoration(
          color: AppTheme.amberOrange,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildLiveScorecard(ScoringProvider scoring, PlayerProvider pp) {
    final match = scoring.match;
    if (match == null) {
      return const Center(
        child: Text('Scorecard is unavailable', style: TextStyle(color: AppTheme.textGrey)),
      );
    }

    return _buildFullScorecard(match, pp);
  }

  Widget _buildFullScorecard(CricketMatch match, PlayerProvider pp) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildScorecardSummary(match),
          const SizedBox(height: 20),
          _buildScorecardInnings(match, match.innings1, 1, pp),
          const SizedBox(height: 20),
          _buildScorecardInnings(match, match.innings2, 2, pp),
          if (match.superOver != null) ...[
            const SizedBox(height: 20),
            _buildBlockTitle('SUPER OVER', Icons.sports_cricket),
            const SizedBox(height: 12),
            _buildScorecardInnings(match, match.superOver!.innings1, 3, pp),
            const SizedBox(height: 20),
            _buildScorecardInnings(match, match.superOver!.innings2, 4, pp),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildScorecardSummary(CricketMatch match) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(match.battingTeamName(1), style: AppTheme.headingSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Text('${match.innings1.totalRuns}/${match.innings1.totalWickets}', style: AppTheme.statValue),
                    Text('(${match.innings1.oversDisplay} ov)', style: AppTheme.caption),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('vs', style: TextStyle(color: AppTheme.textGrey, fontSize: 13, fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(match.battingTeamName(2), style: AppTheme.headingSmall, textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Text('${match.innings2.totalRuns}/${match.innings2.totalWickets}', style: AppTheme.statValue),
                    Text('(${match.innings2.oversDisplay} ov)', style: AppTheme.caption),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Toss: ${match.toss.wonBy} elected to ${match.toss.decision}',
            style: AppTheme.caption.copyWith(fontStyle: FontStyle.italic, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildScorecardInnings(CricketMatch match, Innings innings, int inningsNum, PlayerProvider pp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBlockTitle('${match.battingTeamName(inningsNum).toUpperCase()} INNINGS', Icons.sports_cricket),
        const SizedBox(height: 8),
        _buildBattingTable(innings, match.captainId(inningsNum, batting: true), pp),
        const SizedBox(height: 20),
        _buildBlockTitle('EXTRAS & TOTAL', Icons.add_circle_outline),
        const SizedBox(height: 8),
        _buildExtrasBlock(innings),
        const SizedBox(height: 20),
        _buildBlockTitle('BOWLING', Icons.sports_baseball),
        const SizedBox(height: 8),
        _buildBowlingTable(innings, pp),
        const SizedBox(height: 20),
        _buildBlockTitle('FALL OF WICKETS', Icons.timeline),
        const SizedBox(height: 8),
        _buildFallOfWickets(innings, pp),
      ],
    );
  }

  Widget _buildBlockTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.neonGreen, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.neonGreen,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  Widget _buildBattingTable(Innings innings, String captainId, PlayerProvider pp) {
    if (innings.battingScorecard.isEmpty) {
      return _emptyScorecardBlock('No batting data');
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 3, child: Text('Batsman', style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                Expanded(flex: 2, child: Text('', style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 30, child: Text('R', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 30, child: Text('B', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 30, child: Text('4s', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.electricCyan, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 30, child: Text('6s', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.electricCyan, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 40, child: Text('SR', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          ...innings.battingScorecard.map((entry) {
            final name = pp.getPlayerName(entry.playerId);
            final isCaptain = entry.playerId == captainId;
            final displayName = isCaptain ? '$name (c)' : name;
            final sr = entry.strikeRate.toStringAsFixed(1);
            final isDismissed = entry.dismissalStatus != 'Not Out' &&
                entry.dismissalStatus != 'Batting' &&
                entry.dismissalStatus != 'Yet to Bat';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppTheme.surfaceBg.withValues(alpha: 0.5), width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      displayName,
                      style: TextStyle(
                        color: AppTheme.textWhite,
                        fontSize: 13,
                        fontWeight: isCaptain ? FontWeight.w700 : FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      entry.dismissalText ?? entry.dismissalStatus,
                      style: TextStyle(
                        color: isDismissed ? AppTheme.crimsonRed : AppTheme.textGrey,
                        fontSize: 10,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('${entry.runs}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('${entry.balls}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 13)),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('${entry.fours}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('${entry.sixes}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(sr, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 12)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildExtrasBlock(Innings innings) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text('Extras: ', style: TextStyle(color: AppTheme.textGrey, fontSize: 13)),
              Text('${innings.extras.total} ', style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.w700)),
              const Text('(', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              Text('W ${innings.extras.wides}', style: const TextStyle(color: AppTheme.amberOrange, fontSize: 12, fontWeight: FontWeight.w700)),
              const Text(', ', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              Text('NB ${innings.extras.noballs}', style: const TextStyle(color: AppTheme.amberOrange, fontSize: 12, fontWeight: FontWeight.w700)),
              const Text(', ', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              Text('B ${innings.extras.byes}', style: const TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              const Text(', ', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              Text('LB ${innings.extras.legbyes}', style: const TextStyle(color: AppTheme.textGrey, fontSize: 12)),
              const Text(')', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('TOTAL ', style: TextStyle(color: AppTheme.textGrey, fontSize: 14, fontWeight: FontWeight.w600)),
                Text('${innings.totalRuns}/${innings.totalWickets}', style: const TextStyle(color: AppTheme.textWhite, fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(width: 8),
                Text('( ${innings.oversDisplay} Ov )', style: const TextStyle(color: AppTheme.textGrey, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBowlingTable(Innings innings, PlayerProvider pp) {
    if (innings.bowlingScorecard.isEmpty) {
      return _emptyScorecardBlock('No bowling data');
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: const Row(
              children: [
                Expanded(flex: 3, child: Text('Bowler', style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 35, child: Text('O', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 25, child: Text('M', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 35, child: Text('R', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 30, child: Text('W', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.crimsonRed, fontSize: 11, fontWeight: FontWeight.w700))),
                SizedBox(width: 40, child: Text('Econ', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          ...innings.bowlingScorecard.map((entry) {
            final name = pp.getPlayerName(entry.playerId);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppTheme.surfaceBg.withValues(alpha: 0.5), width: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Expanded(flex: 3, child: Text(name, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis)),
                  SizedBox(width: 35, child: Text(entry.oversDisplay, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13))),
                  SizedBox(width: 25, child: Text('${entry.maidens}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 13))),
                  SizedBox(width: 35, child: Text('${entry.runsConceded}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13))),
                  SizedBox(width: 30, child: Text('${entry.wickets}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.crimsonRed, fontSize: 13, fontWeight: FontWeight.w700))),
                  SizedBox(width: 40, child: Text(entry.economy.toStringAsFixed(1), textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 12))),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFallOfWickets(Innings innings, PlayerProvider pp) {
    if (innings.fallOfWickets.isEmpty) {
      return _emptyScorecardBlock('No wickets fallen');
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: innings.fallOfWickets.asMap().entries.map((e) {
          String fowText = e.value;
          for (final player in pp.players) {
            fowText = fowText.replaceAll(player.playerId, player.name);
          }

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.crimsonRed.withValues(alpha: 0.3), width: 0.5),
            ),
            child: Text(
              fowText,
              style: const TextStyle(color: AppTheme.crimsonRed, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _emptyScorecardBlock(String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(message, style: AppTheme.caption),
      ),
    );
  }


  Widget _buildLiveMomentumBanner(ScoringProvider scoring) {
    final status = scoring.match?.liveBallStatus ?? 'BALL';
    Color bgColor = AppTheme.surfaceBg;
    Color textColor = AppTheme.textWhite;
    double scale = 1.0;

    if (status == 'FOUR!') {
      bgColor = AppTheme.amberOrange.withValues(alpha: 0.2);
      textColor = AppTheme.amberOrange;
      scale = 1.2;
    } else if (status == 'SIX!') {
      bgColor = AppTheme.neonGreen.withValues(alpha: 0.2);
      textColor = AppTheme.neonGreen;
      scale = 1.3;
    } else if (status == 'WICKET!') {
      bgColor = AppTheme.crimsonRed.withValues(alpha: 0.2);
      textColor = AppTheme.crimsonRed;
      scale = 1.3;
    } else if (status.startsWith('WD') || status.startsWith('NB') || status.startsWith('BYE') || status.startsWith('LEG BYE')) {
      bgColor = AppTheme.electricCyan.withValues(alpha: 0.2);
      textColor = AppTheme.electricCyan;
      scale = 1.1;
    } else if (status != 'BALL') {
      bgColor = AppTheme.textGrey.withValues(alpha: 0.2);
      textColor = AppTheme.textWhite;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      color: bgColor,
      child: Center(
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 300),
          child: Text(
            status,
            style: TextStyle(
              color: textColor,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusHeader(ScoringProvider scoring, PlayerProvider pp) {
    final hasMatch = scoring.match != null;
    final innings = hasMatch ? scoring.currentInningsData : null;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.surfaceBg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem('RUNS', innings != null ? '${innings.totalRuns}' : '—', AppTheme.textWhite),
          Container(width: 1, height: 40, color: AppTheme.surfaceBg),
          _statItem('WICKETS', innings != null ? '${innings.totalWickets}' : '—', AppTheme.crimsonRed),
          Container(width: 1, height: 40, color: AppTheme.surfaceBg),
          _statItem('OVERS', innings != null ? innings.oversDisplay : '—', AppTheme.textWhite),
          // Show target for Inning 2 (normal) or Inning 4 (super over)
          if (hasMatch && (scoring.currentInnings == 2 || scoring.currentInnings == 4) && innings?.target != null) ...[
            Container(width: 1, height: 40, color: AppTheme.surfaceBg),
            _statItem('TARGET', '${innings!.target}', AppTheme.neonGreen),
          ],
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, Color valueColor) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.textGrey,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildEntityTrackers(ScoringProvider scoring, PlayerProvider pp) {
    final hasMatch = scoring.match != null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          _buildPlayerTracker(
            'STRIKER',
            hasMatch ? scoring.strikerId : null,
            hasMatch ? scoring.strikerEntry : null,
            pp,
            isStriker: true,
          ),
          const Divider(color: AppTheme.surfaceBg, height: 16),
          _buildPlayerTracker(
            'NON-STRIKER',
            hasMatch ? scoring.nonStrikerId : null,
            hasMatch ? scoring.nonStrikerEntry : null,
            pp,
          ),
          const Divider(color: AppTheme.surfaceBg, height: 16),
          _buildBowlerTracker(scoring, pp),
        ],
      ),
    );
  }

  Widget _buildPlayerTracker(String label, String? playerId, BattingEntry? entry, PlayerProvider pp, {bool isStriker = false}) {
    final name = playerId != null ? pp.getPlayerName(playerId) : '—';
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isStriker && playerId != null ? AppTheme.neonGreen : AppTheme.textDarkGrey,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(color: AppTheme.textWhite, fontSize: 14, fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (entry != null) ...[
          Text(
            '${entry.runs}',
            style: const TextStyle(color: AppTheme.textWhite, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          Text(
            ' (${entry.balls})',
            style: const TextStyle(color: AppTheme.textGrey, fontSize: 12),
          ),
          const SizedBox(width: 8),
          Text(
            '${entry.fours}',
            style: const TextStyle(color: AppTheme.electricCyan, fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const Text('·', style: TextStyle(color: AppTheme.textDarkGrey, fontSize: 12)),
          Text(
            '${entry.sixes}',
            style: const TextStyle(color: AppTheme.electricCyan, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }

  Widget _buildBowlerTracker(ScoringProvider scoring, PlayerProvider pp) {
    final hasMatch = scoring.match != null;
    final name = (hasMatch && scoring.bowlerId != null) ? pp.getPlayerName(scoring.bowlerId!) : '—';
    final entry = hasMatch ? scoring.bowlerEntry : null;

    return Row(
      children: [
        const Icon(Icons.sports_baseball, color: AppTheme.textDarkGrey, size: 14),
        const SizedBox(width: 8),
        const SizedBox(
          width: 70,
          child: Text(
            'BOWLER',
            style: TextStyle(color: AppTheme.textGrey, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1),
          ),
        ),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(color: AppTheme.textWhite, fontSize: 14, fontWeight: FontWeight.w600),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (entry != null) ...[
          Text(
            entry.oversDisplay,
            style: const TextStyle(color: AppTheme.textGrey, fontSize: 12),
          ),
          const SizedBox(width: 6),
          Text(
            '${entry.runsConceded}-',
            style: const TextStyle(color: AppTheme.textWhite, fontSize: 13),
          ),
          Text(
            '${entry.wickets}',
            style: const TextStyle(color: AppTheme.crimsonRed, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }

  Widget _buildKeypad(ScoringProvider scoring, PlayerProvider pp) {
    final enabled = scoring.match != null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _keypadButton('0', AppTheme.textWhite, enabled ? () => _handleRuns(scoring, 0) : null),
              _keypadButton('1', AppTheme.textWhite, enabled ? () => _handleRuns(scoring, 1) : null),
              _keypadButton('2', AppTheme.textWhite, enabled ? () => _handleRuns(scoring, 2) : null),
              _keypadButton('3', AppTheme.textWhite, enabled ? () => _handleRuns(scoring, 3) : null),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _keypadButton('4', AppTheme.electricCyan, enabled ? () => _handleRuns(scoring, 4) : null),
              _keypadButton('6', AppTheme.electricCyan, enabled ? () => _handleRuns(scoring, 6) : null),
              _keypadButton('WD', AppTheme.amberOrange, enabled ? () => _handleWide(scoring) : null),
              _keypadButton('NB', AppTheme.amberOrange, enabled ? () => _handleNoBall(scoring) : null),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _keypadButton('LB', AppTheme.amberOrange, enabled ? () => _handleLegBye(scoring) : null),
              _keypadButton('B', AppTheme.amberOrange, enabled ? () => _handleBye(scoring) : null),
              const Expanded(flex: 2, child: SizedBox()),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: (enabled && scoring.strikerId != null)
                  ? () => _handleWicket(scoring, pp)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.crimsonRed.withValues(alpha: 0.15),
                foregroundColor: AppTheme.crimsonRed,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: const Text(
                'WICKET',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: AppTheme.crimsonRed,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keypadButton(String label, Color textColor, VoidCallback? onTap) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: AppTheme.surfaceBg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              height: 56,
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  color: onTap != null ? textColor : AppTheme.textDarkGrey,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleRuns(ScoringProvider scoring, int runs) async {
    if (scoring.strikerId == null || scoring.bowlerId == null) {
      _checkInitialSelections();
      return;
    }
    await scoring.scoreRuns(runs);
    _postBallCheck(scoring);
  }

  Future<int?> _promptForRuns(String title) async {
    int? runs;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text(title, style: const TextStyle(color: AppTheme.textWhite)),
        content: Wrap(
          spacing: 8,
          children: [0, 1, 2, 3, 4, 5, 6].map((r) => ActionChip(
            label: Text('+ $r', style: const TextStyle(color: AppTheme.textWhite)),
            backgroundColor: AppTheme.surfaceBg,
            onPressed: () {
              runs = r;
              Navigator.pop(ctx);
            },
          )).toList(),
        ),
      ),
    );
    return runs;
  }

  void _handleWide(ScoringProvider scoring) async {
    if (scoring.bowlerId == null) {
      _safeShowModal(() => _showBowlerSelection());
      return;
    }

    // Ask if there's a wicket on the wide
    bool? isWicket = await _promptWicketOnExtra('Wide');
    if (isWicket == null) return;

    if (isWicket) {
      // Show wicket dismissal sheet
      _handleWicketOnExtra(scoring, 'Wide');
    } else {
      // Show extra runs dialog
      final runs = await _promptForRuns('Extra Runs on Wide');
      if (runs != null) await scoring.scoreWide(extraRuns: runs);
      _postBallCheck(scoring);
    }
  }

  void _handleNoBall(ScoringProvider scoring) async {
    if (scoring.bowlerId == null) {
      _safeShowModal(() => _showBowlerSelection());
      return;
    }

    // Ask if there's a wicket on the no-ball
    bool? isWicket = await _promptWicketOnExtra('No Ball');
    if (isWicket == null) return;

    if (isWicket) {
      // Show wicket dismissal sheet
      _handleWicketOnExtra(scoring, 'No Ball');
    } else {
      // Show bat runs dialog
      final runs = await _promptForRuns('Bat/Extra Runs on No Ball');
      if (runs != null) await scoring.scoreNoBall(batRuns: runs);
      _postBallCheck(scoring);
    }
  }

  /// Prompt user to select between extra runs or wicket on a wide/no-ball
  Future<bool?> _promptWicketOnExtra(String extraType) async {
    bool? result;
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text('$extraType - Select Outcome', style: const TextStyle(color: AppTheme.textWhite)),
        content: const Text('Did the batter get out on this delivery?', style: TextStyle(color: AppTheme.textGrey)),
        actions: [
          TextButton(
            onPressed: () { result = false; Navigator.pop(ctx); },
            child: const Text('Just Extra Runs', style: TextStyle(color: AppTheme.neonGreen)),
          ),
          ElevatedButton(
            onPressed: () { result = true; Navigator.pop(ctx); },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonRed),
            child: const Text('Wicket!', style: TextStyle(color: AppTheme.textWhite)),
          ),
        ],
      ),
    );
    return result;
  }

  /// Handle wicket on a wide or no-ball (only Run Out or Stumping allowed)
  void _handleWicketOnExtra(ScoringProvider scoring, String extraType) async {
    if (scoring.strikerId == null || scoring.bowlerId == null) return;

    final pp = context.read<PlayerProvider>();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _buildWicketOnExtraSheet(scoring, pp, extraType),
    );

    if (result == null || !mounted) return;

    // Score the extra first (no-ball or wide with no runs)
    if (extraType == 'Wide') {
      await scoring.scoreWide(extraRuns: 0);
    } else {
      await scoring.scoreNoBall(batRuns: 0);
    }

    // Then score the wicket
    await scoring.scoreWicket(
      result['type'],
      runs: result['runs'] ?? 0,
      dismissalType: result['type'],
      bowlerName: result['bowlerName'],
      fielderId: result['fielderId'],
      fielderName: result['fielderName'],
      dismissalText: result['dismissalText'],
    );

    if (scoring.isMatchEnded) return;

    if (scoring.needsNewBatsman) {
      await _safeShowModal(() => _showNewBatsmanSelection(scoring, pp));
    }

    if (mounted) {
      _postBallCheck(scoring);
    }
  }

  /// Sheet for selecting wicket type on wide/no-ball (restricted to Run Out & Stumping)
  Widget _buildWicketOnExtraSheet(ScoringProvider scoring, PlayerProvider pp, String extraType) {
    String selectedType = 'Run Out';
    String? selectedFielderId;
    int runScored = 0;
    final dismissals = ['Run Out', 'Stumped'];
    final fieldingSquad = scoring.match!.bowlingSquad(scoring.currentInnings);

    return StatefulBuilder(
      builder: (ctx, setModalState) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 24, left: 24, right: 24
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WICKET ON $extraType (Dismissal Type)',
                style: const TextStyle(color: AppTheme.crimsonRed, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: dismissals.map((d) {
                  final isSelected = selectedType == d;
                  return ActionChip(
                    label: Text(d),
                    labelStyle: TextStyle(color: isSelected ? AppTheme.cardBg : AppTheme.textWhite, fontWeight: FontWeight.w600),
                    backgroundColor: isSelected ? AppTheme.crimsonRed : AppTheme.surfaceBg,
                    side: BorderSide.none,
                    onPressed: () => setModalState(() => selectedType = d),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              const Text('FIELDER INVOLVED', style: TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedFielderId,
                decoration: const InputDecoration(filled: true, fillColor: AppTheme.surfaceBg),
                dropdownColor: AppTheme.cardBg,
                style: const TextStyle(color: AppTheme.textWhite),
                items: fieldingSquad.map((id) => DropdownMenuItem(value: id, child: Text(pp.getPlayerName(id)))).toList(),
                onChanged: (v) => setModalState(() => selectedFielderId = v),
              ),
              const SizedBox(height: 20),
              const Text('RUNS COMPLETED', style: TextStyle(color: AppTheme.textGrey, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [0, 1, 2, 3].map((r) {
                  final isSel = runScored == r;
                  return ActionChip(
                    label: Text('$r', style: TextStyle(color: isSel ? AppTheme.cardBg : AppTheme.textWhite)),
                    backgroundColor: isSel ? AppTheme.neonGreen : AppTheme.surfaceBg,
                    onPressed: () => setModalState(() => runScored = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonRed),
                  onPressed: selectedFielderId != null
                      ? () {
                          final bowlerName = pp.getPlayerName(scoring.bowlerId!);
                          final fielderName = pp.getPlayerName(selectedFielderId!);
                          String dText = '';
                          if (selectedType == 'Stumped') {
                            dText = 'st $fielderName b $bowlerName';
                          } else {
                            dText = 'run out ($fielderName)';
                          }

                          Navigator.pop(ctx, {
                            'type': selectedType,
                            'fielderId': selectedFielderId,
                            'fielderName': fielderName,
                            'bowlerName': bowlerName,
                            'runs': runScored,
                            'dismissalText': dText,
                          });
                        }
                      : null,
                  child: const Text('CONFIRM WICKET', style: TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      }
    );
  }

  void _handleBye(ScoringProvider scoring) async {
    if (scoring.bowlerId == null) {
      _safeShowModal(() => _showBowlerSelection());
      return;
    }
    final runs = await _promptForRuns('Byes Scored');
    if (runs != null && runs > 0) await scoring.scoreBye(runs);
  }

  void _handleLegBye(ScoringProvider scoring) async {
    if (scoring.bowlerId == null) {
      _safeShowModal(() => _showBowlerSelection());
      return;
    }
    final runs = await _promptForRuns('Leg Byes Scored');
    if (runs != null && runs > 0) await scoring.scoreLegBye(runs);
  }

  void _handleWicket(ScoringProvider scoring, PlayerProvider pp) async {
    if (scoring.strikerId == null || scoring.bowlerId == null) return;

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _buildComplexDismissalSheet(scoring, pp),
    );

    if (result == null || !mounted) return;

    await scoring.scoreWicket(
      result['type'],
      runs: result['runs'] ?? 0,
      dismissalType: result['type'],
      bowlerName: result['bowlerName'],
      fielderId: result['fielderId'],
      fielderName: result['fielderName'],
      dismissalText: result['dismissalText'],
    );

    if (scoring.isMatchEnded) return;

    if (scoring.needsNewBatsman) {
      await _safeShowModal(() => _showNewBatsmanSelection(scoring, pp));
    }

    if (mounted) {
      _postBallCheck(scoring);
    }
  }

  Widget _buildComplexDismissalSheet(ScoringProvider scoring, PlayerProvider pp) {
    String selectedType = 'Bowled';
    String? selectedFielderId;
    int runScored = 0;
    final dismissals = ['Bowled', 'Caught', 'Run Out', 'Stumped', 'LBW', 'Caught & Bowled', 'Hit Wicket', 'Retired'];
    final fieldingSquad = scoring.match!.bowlingSquad(scoring.currentInnings);

    return StatefulBuilder(
      builder: (ctx, setModalState) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 24, left: 24, right: 24
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('DISMISSAL TYPE', style: TextStyle(color: AppTheme.crimsonRed, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: dismissals.map((d) {
                  final isSelected = selectedType == d;
                  return ActionChip(
                    label: Text(d),
                    labelStyle: TextStyle(color: isSelected ? AppTheme.cardBg : AppTheme.textWhite, fontWeight: FontWeight.w600),
                    backgroundColor: isSelected ? AppTheme.crimsonRed : AppTheme.surfaceBg,
                    side: BorderSide.none,
                    onPressed: () => setModalState(() {
                      selectedType = d;
                      if (d == 'Bowled' || d == 'LBW' || d == 'Hit Wicket' || d == 'Caught & Bowled' || d == 'Retired') {
                        selectedFielderId = null;
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              if (selectedType == 'Caught' || selectedType == 'Run Out' || selectedType == 'Stumped') ...[
                const Text('FIELDER INVOLVED', style: TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedFielderId,
                  decoration: const InputDecoration(filled: true, fillColor: AppTheme.surfaceBg),
                  dropdownColor: AppTheme.cardBg,
                  style: const TextStyle(color: AppTheme.textWhite),
                  items: fieldingSquad.map((id) => DropdownMenuItem(value: id, child: Text(pp.getPlayerName(id)))).toList(),
                  onChanged: (v) => setModalState(() => selectedFielderId = v),
                ),
                const SizedBox(height: 20),
              ],
              if (selectedType == 'Run Out') ...[
                const Text('RUNS COMPLETED', style: TextStyle(color: AppTheme.textGrey, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 2)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [0, 1, 2, 3].map((r) {
                    final isSel = runScored == r;
                    return ActionChip(
                      label: Text('$r', style: TextStyle(color: isSel ? AppTheme.cardBg : AppTheme.textWhite)),
                      backgroundColor: isSel ? AppTheme.neonGreen : AppTheme.surfaceBg,
                      onPressed: () => setModalState(() => runScored = r),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimsonRed),
                  onPressed: () {
                    final bowlerName = pp.getPlayerName(scoring.bowlerId!);
                    String dText = '';
                    if (selectedType == 'Bowled') dText = 'b $bowlerName';
                    else if (selectedType == 'Caught') dText = 'c ${selectedFielderId != null ? pp.getPlayerName(selectedFielderId!) : 'Unknown'} b $bowlerName';
                    else if (selectedType == 'Caught & Bowled') dText = 'c & b $bowlerName';
                    else if (selectedType == 'LBW') dText = 'lbw b $bowlerName';
                    else if (selectedType == 'Stumped') dText = 'st ${selectedFielderId != null ? pp.getPlayerName(selectedFielderId!) : 'Unknown'} b $bowlerName';
                    else if (selectedType == 'Run Out') dText = 'run out (${selectedFielderId != null ? pp.getPlayerName(selectedFielderId!) : 'Unknown'})';
                    else if (selectedType == 'Hit Wicket') dText = 'hit wicket b $bowlerName';
                    else if (selectedType == 'Retired') dText = 'retired hurt';

                    Navigator.pop(ctx, {
                      'type': selectedType,
                      'fielderId': selectedFielderId,
                      'fielderName': selectedFielderId != null ? pp.getPlayerName(selectedFielderId!) : null,
                      'bowlerName': bowlerName,
                      'runs': runScored,
                      'dismissalText': dText,
                    });
                  },
                  child: const Text('CONFIRM WICKET', style: TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      }
    );
  }

  Future<void> _showNewBatsmanSelection(ScoringProvider scoring, PlayerProvider pp) {
    final remaining = scoring.getRemainingBatsmen();
    if (remaining.isEmpty) return Future.value();

    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          // Use the same card background so ListTile ink splashes are visible
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'SELECT NEW BATSMAN',
                  style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const Divider(color: AppTheme.surfaceBg, height: 1),
              ...remaining.map((id) {
                return ListTile(
                  leading: const Icon(Icons.person, color: AppTheme.textGrey),
                  title: Text(
                    pp.getPlayerName(id),
                    style: const TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    scoring.selectNewBatsman(id);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showOpenerSelection() {
    return _showInningsInitializationDialog();
  }

  /// Unified initialization dialog for Striker, Non-Striker, and Bowler at inning start
  Future<void> _showInningsInitializationDialog() {
    final scoring = context.read<ScoringProvider>();
    final pp = context.read<PlayerProvider>();
    if (scoring.match == null) return Future.value();

    final squad = scoring.match!.battingSquad(scoring.currentInnings);
    final availableBowlers = scoring.getAvailableBowlers();
    
    String? striker;
    String? nonStriker;
    String? bowler;

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.cardBg,
            title: Text(
              'Inning ${scoring.currentInnings} - Setup',
              style: const TextStyle(color: AppTheme.textWhite, fontSize: 16, fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Striker selection
                DropdownButtonFormField<String>(
                  value: striker,
                  decoration: const InputDecoration(
                    labelText: 'Striker',
                    filled: true,
                    fillColor: AppTheme.surfaceBg,
                  ),
                  dropdownColor: AppTheme.cardBg,
                  style: const TextStyle(color: AppTheme.textWhite),
                  items: squad
                      .where((id) => id != nonStriker)
                      .map((id) => DropdownMenuItem(value: id, child: Text(pp.getPlayerName(id))))
                      .toList(),
                  onChanged: (v) => setDialogState(() => striker = v),
                ),
                const SizedBox(height: 16),
                
                // Non-Striker selection
                DropdownButtonFormField<String>(
                  value: nonStriker,
                  decoration: const InputDecoration(
                    labelText: 'Non-Striker',
                    filled: true,
                    fillColor: AppTheme.surfaceBg,
                  ),
                  dropdownColor: AppTheme.cardBg,
                  style: const TextStyle(color: AppTheme.textWhite),
                  items: squad
                      .where((id) => id != striker)
                      .map((id) => DropdownMenuItem(value: id, child: Text(pp.getPlayerName(id))))
                      .toList(),
                  onChanged: (v) => setDialogState(() => nonStriker = v),
                ),
                const SizedBox(height: 16),
                
                // Bowler selection
                DropdownButtonFormField<String>(
                  value: bowler,
                  decoration: const InputDecoration(
                    labelText: 'Opening Bowler',
                    filled: true,
                    fillColor: AppTheme.surfaceBg,
                  ),
                  dropdownColor: AppTheme.cardBg,
                  style: const TextStyle(color: AppTheme.textWhite),
                  items: availableBowlers.map((id) => DropdownMenuItem(value: id, child: Text(pp.getPlayerName(id)))).toList(),
                  onChanged: (v) => setDialogState(() => bowler = v),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: (striker != null && nonStriker != null && bowler != null)
                    ? () async {
                        await scoring.setOpeners(striker!, nonStriker!);
                        await scoring.setBowler(bowler!);
                        if (mounted) Navigator.pop(ctx);
                      }
                    : null,
                child: const Text('Confirm & Start'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showBowlerSelection() {
    final scoring = context.read<ScoringProvider>();
    final pp = context.read<PlayerProvider>();
    if (scoring.match == null) return Future.value();

    final available = scoring.getAvailableBowlers();

    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'SELECT BOWLER',
                  style: TextStyle(
                    color: AppTheme.neonGreen,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const Divider(color: AppTheme.surfaceBg, height: 1),
              ...available.map((id) {
                final entry = scoring.currentInningsData.bowlingScorecard
                    .where((b) => b.playerId == id)
                    .toList();
                final overs = entry.isNotEmpty ? entry.first.oversDisplay : '0.0';
                return ListTile(
                  leading: const Icon(Icons.sports_baseball, color: AppTheme.textGrey),
                  title: Text(
                    pp.getPlayerName(id),
                    style: const TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.w600),
                  ),
                  trailing: Text(
                    '$overs ov',
                    style: const TextStyle(color: AppTheme.textGrey, fontSize: 12),
                  ),
                  onTap: () {
                    scoring.setBowler(id);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchEndedScreen(ScoringProvider scoring, PlayerProvider pp) {
    final match = scoring.match!;
    final isSuperOver = match.superOver != null;
    final i1 = isSuperOver ? match.superOver!.innings1 : match.innings1;
    final i2 = isSuperOver ? match.superOver!.innings2 : match.innings2;

    String result;
    if (i2.totalRuns >= (i2.target ?? 0)) {
      result = '${match.battingTeamName(isSuperOver ? 4 : 2)} won by ${match.battingSquad(isSuperOver ? 4 : 2).length - 1 - i2.totalWickets} wickets${isSuperOver ? ' (Super Over)' : ''}';
    } else if (i1.totalRuns > i2.totalRuns) {
      result = '${match.battingTeamName(isSuperOver ? 3 : 1)} won by ${i1.totalRuns - i2.totalRuns} runs${isSuperOver ? ' (Super Over)' : ''}';
    } else {
      result = 'Match Tied${isSuperOver ? ' (Super Over)' : ''}';
    }

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.emoji_events, color: AppTheme.neonGreen, size: 72),
              const SizedBox(height: 24),
              const Text(
                'MATCH COMPLETED',
                style: TextStyle(
                  color: AppTheme.neonGreen,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                result,
                style: const TextStyle(color: AppTheme.textWhite, fontSize: 16, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      Text(match.teamAName, style: AppTheme.headingSmall),
                      Text('${i1.totalRuns}/${i1.totalWickets}', style: AppTheme.statValue),
                    ],
                  ),
                  const SizedBox(width: 32),
                  const Text('vs', style: TextStyle(color: AppTheme.textGrey, fontSize: 14)),
                  const SizedBox(width: 32),
                  Column(
                    children: [
                      Text(match.teamBName, style: AppTheme.headingSmall),
                      Text('${i2.totalRuns}/${i2.totalWickets}', style: AppTheme.statValue),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.home),
                label: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTieScreen(ScoringProvider scoring, PlayerProvider pp) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.balance, color: AppTheme.amberOrange, size: 72),
              const SizedBox(height: 24),
              const Text(
                'MATCH TIED!',
                style: TextStyle(
                  color: AppTheme.amberOrange,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Scores are perfectly level. Do you want to initiate a Super Over tie-breaker?',
                style: TextStyle(color: AppTheme.textWhite, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.neonGreen,
                  foregroundColor: AppTheme.scaffoldBg,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                ),
                onPressed: () {
                  scoring.startSuperOver();
                  _safeShowModal(() => _showOpenerSelection());
                },
                child: const Text('INITIATE SUPER OVER', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => scoring.declineSuperOver(),
                child: const Text('End as Tie', style: TextStyle(color: AppTheme.textGrey)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}