import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/stats_provider.dart';
import 'package:stumptrac/screens/players/player_profile_screen.dart';
import 'package:stumptrac/widgets/player_avatar.dart';

class StatsTab extends StatefulWidget {
  const StatsTab({super.key});

  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  // Keeps track of which section is currently expanded to fill the page. Null means normal view.
  String? _expandedSectionTitle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StatsProvider>(context, listen: false).computeStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<PlayerProvider, StatsProvider>(
      builder: (context, playerProvider, statsProvider, _) {
        final players = playerProvider.players;

        if (statsProvider.isLoading) {
          return const Scaffold(
            backgroundColor: AppTheme.scaffoldBg,
            body: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.neonGreen),
              ),
            ),
          );
        }

        // ─── 1. FETCH BASE LEADERBOARDS FROM PROVIDER ───
        final rawRuns = statsProvider.getMostRunsLeaderboard(players);
        final rawWickets = statsProvider.getMostWicketsLeaderboard(players);
        
        final rawEcon = statsProvider.recordKings.bestEconomy.map((record) => {
          'playerId': record.playerId,
          'value': record.value,
          'display': '${record.displayValue} rpo',
        }).toList();

        final rawStrikers = statsProvider.battingLeaderboard
            .map((s) => {
                  'playerId': s.playerId,
                  'value': s.strikeRate,
                  'totalRuns': s.totalRuns, 
                })
            .toList();

        final rawBoundaries = statsProvider.battingLeaderboard.map((s) {
          return {
            'playerId': s.playerId,
            'value': s.totalFours + s.totalSixes,
            'fours': s.totalFours,
            'sixes': s.totalSixes,
            'totalRuns': s.totalRuns, 
          };
        }).toList();

        final rawImpact = players.map((player) {
          final statsMap = statsProvider.getPlayerStats(player.playerId);
          final double totalPoints = ((statsMap['totalRuns'] ?? 0) * 1.5) + ((statsMap['totalWickets'] ?? 0) * 25.0);
          return {
            'playerId': player.playerId,
            'value': totalPoints,
          };
        }).toList();

        // ─── 2. APPLY ELIGIBILITY PIPELINES PERMANENTLY ───
        final bool isExpanded = _expandedSectionTitle != null;

        final runsLeaderboard = _processLeaderboard(rawRuns, isExpanded, _expandedSectionTitle == 'ORANGE CAP', (item) {
          return (item['value'] as num) > 10;
        }, (a, b) => (b['value'] as num).compareTo(a['value'] as num));

        final wicketsLeaderboard = _processLeaderboard(rawWickets, isExpanded, _expandedSectionTitle == 'PURPLE CAP', (item) {
          return (item['value'] as num) >= 1;
        }, (a, b) => (b['value'] as num).compareTo(a['value'] as num));

        final superStrikersLeaderboard = _processLeaderboard(rawStrikers, isExpanded, _expandedSectionTitle == 'SUPER STRIKERS', (item) {
          return (item['totalRuns'] as num) > 10;
        }, (a, b) => (b['value'] as double).compareTo(a['value'] as double));

        final impactPointsLeaderboard = _processLeaderboard(rawImpact, isExpanded, _expandedSectionTitle == 'IMPACT POINTS', (item) {
          return (item['value'] as double) > 0;
        }, (a, b) => (b['value'] as double).compareTo(a['value'] as double));

        final bestEconLeaderboard = _processLeaderboard(rawEcon, isExpanded, _expandedSectionTitle == 'BEST ECONOMY RATES', (item) {
          final stats = statsProvider.getPlayerStats(item['playerId']);
          return (stats['totalWickets'] ?? 0) >= 1;
        }, (a, b) => (a['value'] as num).compareTo(b['value'] as num));

        final boundariesLeaderboard = _processLeaderboard(rawBoundaries, isExpanded, _expandedSectionTitle == 'MOST BOUNDARIES', (item) {
          return (item['totalRuns'] as num) > 10 && (item['value'] as int) > 0;
        }, (a, b) => (b['value'] as int).compareTo(a['value'] as int));

        // ─── 3. EXTRACT HIGHLIGHT HERO CARDS DATA ───
        final topRunsPlayer = runsLeaderboard.isNotEmpty ? _getSafePlayer(runsLeaderboard.first['playerId'], playerProvider) : null;
        final topRunsValue = runsLeaderboard.isNotEmpty ? runsLeaderboard.first['value'].toString() : '0';

        final topWicketsPlayer = wicketsLeaderboard.isNotEmpty ? _getSafePlayer(wicketsLeaderboard.first['playerId'], playerProvider) : null;
        final topWicketsValue = wicketsLeaderboard.isNotEmpty ? wicketsLeaderboard.first['value'].toString() : '0';

        final topMvpPlayer = impactPointsLeaderboard.isNotEmpty ? _getSafePlayer(impactPointsLeaderboard.first['playerId'], playerProvider) : null;
        final topMvpValue = impactPointsLeaderboard.isNotEmpty ? (impactPointsLeaderboard.first['value'] as double).toStringAsFixed(0) : '0';

        return Scaffold(
          backgroundColor: AppTheme.scaffoldBg,
          appBar: AppBar(
            backgroundColor: AppTheme.scaffoldBg,
            elevation: 0,
            title: Text(
              isExpanded ? _expandedSectionTitle! : 'LEADERBOARDS',
              style: const TextStyle(color: AppTheme.textWhite, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 2.0),
            ),
            centerTitle: true,
            leading: isExpanded 
                ? IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite, size: 20),
                    onPressed: () => setState(() => _expandedSectionTitle = null),
                  )
                : null,
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await statsProvider.computeStats();
            },
            color: AppTheme.neonGreen,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isExpanded) ...[
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildTopWinnerCard('ORANGE CAP WINNER', topRunsPlayer?.name ?? 'No Data', '$topRunsValue runs', const Color(0xFFFF6D00), 'Most Runs Total', topRunsPlayer?.primaryRole ?? 'Batsman'),
                          const SizedBox(width: 12),
                          _buildTopWinnerCard('PURPLE CAP WINNER', topWicketsPlayer?.name ?? 'No Data', '$topWicketsValue wkts', const Color(0xFF7B1FA2), 'Most Wickets Total', topWicketsPlayer?.primaryRole ?? 'Bowler'),
                          const SizedBox(width: 12),
                          _buildTopWinnerCard('TOURNAMENT MVP', topMvpPlayer?.name ?? 'No Data', '$topMvpValue pts', const Color(0xFF00BFA5), 'Impact Index Points', topMvpPlayer?.primaryRole ?? 'All-Rounder'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // ─── RENDER CARDS CONDITIONALLY ───
                  _shouldShow('ORANGE CAP') ? _buildLeaderboardCard(context, 'ORANGE CAP', Icons.workspace_premium, runsLeaderboard, 'Runs', playerProvider) : const SizedBox.shrink(),
                  _shouldShow('PURPLE CAP') ? _buildLeaderboardCard(context, 'PURPLE CAP', Icons.military_tech, wicketsLeaderboard, 'Wickets', playerProvider) : const SizedBox.shrink(),
                  _shouldShow('SUPER STRIKERS') ? _buildLeaderboardCard(context, 'SUPER STRIKERS', Icons.bolt, superStrikersLeaderboard, 'S/R', playerProvider, isDecimal: true) : const SizedBox.shrink(),
                  _shouldShow('IMPACT POINTS') ? _buildLeaderboardCard(context, 'IMPACT POINTS', Icons.star, impactPointsLeaderboard, 'Points', playerProvider, isMvpPoints: true) : const SizedBox.shrink(),
                  _shouldShow('BEST ECONOMY RATES') ? _buildLeaderboardCard(context, 'BEST ECONOMY RATES', Icons.speed, bestEconLeaderboard, 'Econ', playerProvider, isEconomy: true) : const SizedBox.shrink(),
                  _shouldShow('MOST BOUNDARIES') ? _buildLeaderboardCard(context, 'MOST BOUNDARIES', Icons.grid_view_rounded, boundariesLeaderboard, 'Total', playerProvider, isBoundaryTrack: true) : const SizedBox.shrink(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ─── HELPER ALGORITHMS ───
  bool _shouldShow(String title) {
    return _expandedSectionTitle == null || _expandedSectionTitle == title;
  }

  List<Map<String, dynamic>> _processLeaderboard(
    List<Map<String, dynamic>> list,
    bool isAnyExpanded,
    bool isThisExpanded,
    bool Function(Map<String, dynamic>) testCriteria,
    int Function(Map<String, dynamic>, Map<String, dynamic>) sortPattern,
  ) {
    // 1. FILTER list permanently by minimum performance qualifications first
    final qualifiedList = list.where(testCriteria).toList()..sort(sortPattern);

    if (isAnyExpanded) {
      if (!isThisExpanded) return [];
      return qualifiedList; // Show all eligible entries
    }
    
    // Otherwise return top 5 elements for standard dashboard display
    return qualifiedList.take(5).toList();
  }

  dynamic _getSafePlayer(dynamic id, PlayerProvider pp) {
    if (pp.players.isEmpty) return null;
    try {
      return pp.players.firstWhere((p) => p.playerId == id.toString());
    } catch (_) {
      return null;
    }
  }

  Widget _buildTopWinnerCard(String header, String name, String value, Color color, String subLabel, String role) {
    return Container(
      width: 185,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            child: Text(header, style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
          ),
          const SizedBox(height: 14),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.textWhite, fontSize: 16, fontWeight: FontWeight.bold)),
          Text(role, style: const TextStyle(color: AppTheme.textGrey, fontSize: 10)),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(subLabel, style: const TextStyle(color: AppTheme.textGrey, fontSize: 9, fontWeight: FontWeight.w600)),
              Text(value, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildLeaderboardCard(
    BuildContext context,
    String title,
    IconData icon,
    List<Map<String, dynamic>> displayList,
    String labelText,
    PlayerProvider pp, {
    bool isEconomy = false,
    bool isDecimal = false,
    bool isBoundaryTrack = false,
    bool isMvpPoints = false,
  }) {
    final bool isCurrentExpanded = _expandedSectionTitle == title;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(color: AppTheme.cardBg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Icon(icon, color: AppTheme.neonGreen, size: 18),
                const SizedBox(width: 8),
                Text(title, style: const TextStyle(color: AppTheme.neonGreen, fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: AppTheme.surfaceBg,
            child: Row(
              children: [
                const SizedBox(width: 24, child: Text('#', style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold))),
                const Expanded(child: Text('PLAYER', style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold))),
                if (isBoundaryTrack) ...[
                  const SizedBox(width: 35, child: Text('4S', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold))),
                  const SizedBox(width: 35, child: Text('6S', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold))),
                  const SizedBox(width: 45, child: Text('TOT', textAlign: TextAlign.right, style: TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold))),
                ] else ...[
                  Text(labelText.toUpperCase(), style: const TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.bold)),
                ]
              ],
            ),
          ),
          if (displayList.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: Text('No players qualified under minimum track criteria yet.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textGrey, fontSize: 12))),
            )
          else
            ...displayList.asMap().entries.map((entry) {
              final index = entry.key + 1;
              final dataItem = entry.value;
              final player = _getSafePlayer(dataItem['playerId'], pp);
              final rawVal = dataItem['value'];

              if (player == null) return const SizedBox.shrink();

              return InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => PlayerProfileScreen(player: player))),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppTheme.surfaceBg.withOpacity(0.3), width: 0.5))),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text('$index', style: TextStyle(color: index == 1 ? AppTheme.neonGreen : AppTheme.textGrey, fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                      const SizedBox(width: 4),
                      PlayerAvatar(size: 26),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(player.name, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                      ),
                      if (isBoundaryTrack) ...[
                        SizedBox(width: 35, child: Text('${dataItem['fours']}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 12, fontWeight: FontWeight.w500))),
                        SizedBox(width: 35, child: Text('${dataItem['sixes']}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textGrey, fontSize: 12, fontWeight: FontWeight.w500))),
                        SizedBox(width: 45, child: Text('$rawVal', textAlign: TextAlign.right, style: const TextStyle(color: AppTheme.textWhite, fontSize: 13, fontWeight: FontWeight.bold))),
                      ] else ...[
                        Text(
                          isMvpPoints 
                              ? (rawVal as double).toStringAsFixed(0) 
                              : (dataItem['display'] ?? (isDecimal || rawVal is double ? (rawVal as num).toStringAsFixed(1) : rawVal.toString())),
                          style: TextStyle(color: isEconomy ? const Color(0xFFFFB300) : AppTheme.textWhite, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ]
                    ],
                  ),
                ),
              );
            }),
            
          // Only offer show expansion controls if there are records to display
          if (displayList.isNotEmpty)
            InkWell(
              onTap: () {
                setState(() {
                  if (isCurrentExpanded) {
                    _expandedSectionTitle = null; 
                  } else {
                    _expandedSectionTitle = title; 
                  }
                });
              },
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isCurrentExpanded ? 'SHOW LESS' : 'SHOW MORE',
                      style: const TextStyle(color: AppTheme.textGrey, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      isCurrentExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      size: 14,
                      color: AppTheme.textGrey,
                    ),
                  ],
                ),
              ),
            )
        ],
      ),
    );
  }
}