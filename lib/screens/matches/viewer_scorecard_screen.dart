import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/services/firestore_service.dart';

class ViewerScorecardScreen extends StatefulWidget {
  final String matchId;
  final bool isLive;

  const ViewerScorecardScreen({
    super.key,
    required this.matchId,
    this.isLive = false,
  });

  @override
  State<ViewerScorecardScreen> createState() => _ViewerScorecardScreenState();
}

class _ViewerScorecardScreenState extends State<ViewerScorecardScreen>
    with TickerProviderStateMixin { // <-- FIXED: Changed to TickerProviderStateMixin
  final FirestoreService _firestoreService = FirestoreService();
  late TabController _tabController;
  CricketMatch? _match;
  StreamSubscription? _streamSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadMatch();
  }

  void _loadMatch() {
    if (widget.isLive) {
      _streamSub = _firestoreService.matchStream(widget.matchId).listen((match) {
        if (mounted) {
          setState(() {
          _match = match;
          _updateTabController();
        });
        }
      });
    } else {
      _firestoreService.matchStream(widget.matchId).first.then((match) {
        if (mounted) {
          setState(() {
          _match = match;
          _updateTabController();
        });
        }
      });
    }
  }

  void _updateTabController() {
    final hasSuperOver = _match?.superOver != null;
    final length = hasSuperOver ? 3 : 2;
    if (_tabController.length != length) {
      final oldIndex = _tabController.index;
      
      // <-- FIXED: Cache the old controller to safely dispose it after re-initialization
      final oldController = _tabController; 
      
      _tabController = TabController(
        length: length,
        vsync: this,
        initialIndex: oldIndex < length ? oldIndex : 0,
      );

      // <-- FIXED: Safely dispose the old controller now that the new one is created
      oldController.dispose();

      // Trigger a rebuild to reflect the new controller in the TabBar and TabBarView
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _streamSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_match == null) {
      return Scaffold(
        backgroundColor: AppTheme.scaffoldBg,
        appBar: AppBar(
          backgroundColor: AppTheme.scaffoldBg,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.neonGreen),
        ),
      );
    }

    final match = _match!;
    final playerProvider = context.read<PlayerProvider>();

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverAppBar(
            pinned: true,
            // 1. Increased from 180 to 220 to give the elements breathing room alongside the TabBar
            expandedHeight: 220, 
            backgroundColor: AppTheme.cardBg,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              // 2. CollapseMode.pin keeps it smooth during scroll squeeze animations
              collapseMode: CollapseMode.pin,
              background: _buildSummaryHeader(match, playerProvider),
            ),
            bottom: TabBar(
              controller: _tabController,
              indicatorColor: AppTheme.neonGreen,
              indicatorWeight: 3,
              labelColor: AppTheme.neonGreen,
              unselectedLabelColor: AppTheme.textGrey,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1),
              tabs: [
                const Tab(text: 'INNINGS 1'),
                const Tab(text: 'INNINGS 2'),
                if (match.superOver != null) const Tab(text: 'SUPER OVER'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildInningsView(match, match.innings1, 1, playerProvider),
            _buildInningsView(match, match.innings2, 2, playerProvider),
            if (match.superOver != null) _buildSuperOverView(match, playerProvider),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(CricketMatch match, PlayerProvider pp) {
    return Container(
      // 3. Adjusted vertical padding down to handle bounds on small screen form factors safely
      padding: const EdgeInsets.fromLTRB(16, 50, 16, 55),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.cardBg, AppTheme.scaffoldBg],
        ),
      ),
      // 4. Wrapped in a non-scrollable SingleChildScrollView to cleanly absorb 
      // shrinking height constraints while scrolling without throwing an exception.
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ─── Live Momentum Banner ───
            if (widget.isLive) _buildLiveMomentumBanner(match),

            // Status badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: match.matchStatus == 'live'
                    ? AppTheme.neonGreen.withValues(alpha: 0.15)
                    : AppTheme.surfaceBg,
                borderRadius: BorderRadius.circular(20),
                border: match.matchStatus == 'live'
                    ? Border.all(color: AppTheme.neonGreen.withValues(alpha: 0.4))
                    : null,
              ),
              child: Text(
                match.matchStatus == 'live' ? '● LIVE' : 'COMPLETED',
                style: TextStyle(
                  color: match.matchStatus == 'live'
                      ? AppTheme.neonGreen
                      : AppTheme.textGrey,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Teams & Scores
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        match.teamAName,
                        style: AppTheme.headingSmall,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${match.innings1.totalRuns}/${match.innings1.totalWickets}',
                        style: AppTheme.statValue,
                      ),
                      Text(
                        '(${match.innings1.oversDisplay} ov)',
                        style: AppTheme.caption,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'vs',
                    style: TextStyle(
                      color: AppTheme.textGrey,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        match.teamBName,
                        style: AppTheme.headingSmall,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${match.innings2.totalRuns}/${match.innings2.totalWickets}',
                        style: AppTheme.statValue,
                      ),
                      Text(
                        '(${match.innings2.oversDisplay} ov)',
                        style: AppTheme.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Toss: ${match.toss.wonBy} elected to ${match.toss.decision}',
              style: AppTheme.caption.copyWith(fontStyle: FontStyle.italic, fontSize: 11),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveMomentumBanner(CricketMatch match) {
    final status = match.liveBallStatus;
    if (status == 'BALL') return const SizedBox.shrink();

    Color bgColor = AppTheme.surfaceBg;
    Color textColor = AppTheme.textWhite;
    double scale = 1.0;

    if (status == 'FOUR!') {
      bgColor = AppTheme.amberOrange.withValues(alpha: 0.2);
      textColor = AppTheme.amberOrange;
      scale = 1.1;
    } else if (status == 'SIX!') {
      bgColor = AppTheme.neonGreen.withValues(alpha: 0.2);
      textColor = AppTheme.neonGreen;
      scale = 1.2;
    } else if (status == 'WICKET!') {
      bgColor = AppTheme.crimsonRed.withValues(alpha: 0.2);
      textColor = AppTheme.crimsonRed;
      scale = 1.2;
    } else if (status.startsWith('WD') || status.startsWith('NB') || status.startsWith('BYE') || status.startsWith('LEG BYE')) {
      bgColor = AppTheme.electricCyan.withValues(alpha: 0.2);
      textColor = AppTheme.electricCyan;
      scale = 1.05;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 300),
          child: Text(
            status,
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInningsView(CricketMatch match, Innings innings, int inningsNum, PlayerProvider pp) {
    final captainId = match.captainId(inningsNum, batting: true);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBlockTitle('BATTING', Icons.sports_cricket),
          const SizedBox(height: 8),
          _buildBattingTable(innings, captainId, pp),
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
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSuperOverView(CricketMatch match, PlayerProvider pp) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBlockTitle('${match.battingTeamName(3).toUpperCase()} INNINGS', Icons.sports_cricket),
          const SizedBox(height: 8),
          _buildBattingTable(match.superOver!.innings1, match.captainId(3, batting: true), pp),
          const SizedBox(height: 8),
          _buildBowlingTable(match.superOver!.innings1, pp),
          const SizedBox(height: 20),
          _buildBlockTitle('${match.battingTeamName(4).toUpperCase()} INNINGS', Icons.sports_cricket),
          const SizedBox(height: 8),
          _buildBattingTable(match.superOver!.innings2, match.captainId(4, batting: true), pp),
          const SizedBox(height: 8),
          _buildBowlingTable(match.superOver!.innings2, pp),
          const SizedBox(height: 40),
        ],
      ),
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
      return _emptyBlock('No batting data');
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
                    child: Text(
                      '${entry.runs}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${entry.balls}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textGrey, fontSize: 13),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${entry.fours}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${entry.sixes}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.electricCyan, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      sr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textGrey, fontSize: 12),
                    ),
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
              Text('(', style: TextStyle(color: AppTheme.textGrey, fontSize: 12)),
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
                Text(
                  '${innings.totalRuns}/${innings.totalWickets}',
                  style: const TextStyle(color: AppTheme.textWhite, fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Text(
                  '( ${innings.oversDisplay} Ov )',
                  style: const TextStyle(color: AppTheme.textGrey, fontSize: 14),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBowlingTable(Innings innings, PlayerProvider pp) {
    if (innings.bowlingScorecard.isEmpty) {
      return _emptyBlock('No bowling data');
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
                  Expanded(
                    flex: 3,
                    child: Text(name, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
                  ),
                  SizedBox(
                    width: 35,
                    child: Text(entry.oversDisplay, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13)),
                  ),
                  SizedBox(
                    width: 25,
                    child: Text('${entry.maidens}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 13)),
                  ),
                  SizedBox(
                    width: 35,
                    child: Text('${entry.runsConceded}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13)),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text('${entry.wickets}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.crimsonRed, fontSize: 13, fontWeight: FontWeight.w700)),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(entry.economy.toStringAsFixed(1), textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 12)),
                  ),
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
      return _emptyBlock('No wickets fallen');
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

  Widget _emptyBlock(String msg) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Text(msg, style: AppTheme.caption),
      ),
    );
  }
}