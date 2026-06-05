import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/stats_provider.dart';
import 'package:stumptrac/screens/players/player_profile_screen.dart';
import 'package:stumptrac/widgets/player_avatar.dart';

class LeaderboardsScreen extends StatefulWidget {
  const LeaderboardsScreen({super.key});

  @override
  State<LeaderboardsScreen> createState() => _LeaderboardsScreenState();
}

class _LeaderboardsScreenState extends State<LeaderboardsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<PlayerProvider, StatsProvider>(
      builder: (context, playerProvider, statsProvider, _) {
        return Scaffold(
          backgroundColor: AppTheme.scaffoldBg,
          appBar: AppBar(
            backgroundColor: AppTheme.scaffoldBg,
            elevation: 0,
            title: const Text(
              'Leaderboards',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            centerTitle: false,
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppTheme.neonGreen,
              unselectedLabelColor: AppTheme.textGrey,
              indicatorColor: AppTheme.neonGreen,
              isScrollable: true,
              tabs: const [
                Tab(text: 'Top Batters'),
                Tab(text: 'Top Bowlers'),
                Tab(text: 'Most Runs'),
                Tab(text: 'Most Wickets'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabController,
            children: [
              _buildBattingAverageLeaderboard(playerProvider, statsProvider),
              _buildBowlingAverageLeaderboard(playerProvider, statsProvider),
              _buildMostRunsLeaderboard(playerProvider, statsProvider),
              _buildMostWicketsLeaderboard(playerProvider, statsProvider),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBattingAverageLeaderboard(PlayerProvider pp, StatsProvider sp) {
    final leaderboard = sp.getBattingAverageLeaderboard(pp.players);
    return _buildLeaderboardList(leaderboard, pp, sp, 'Avg');
  }

  Widget _buildBowlingAverageLeaderboard(PlayerProvider pp, StatsProvider sp) {
    final leaderboard = sp.getBowlingAverageLeaderboard(pp.players);
    return _buildLeaderboardList(leaderboard, pp, sp, 'Avg');
  }

  Widget _buildMostRunsLeaderboard(PlayerProvider pp, StatsProvider sp) {
    final leaderboard = sp.getMostRunsLeaderboard(pp.players);
    return _buildLeaderboardList(leaderboard, pp, sp, 'Runs');
  }

  Widget _buildMostWicketsLeaderboard(PlayerProvider pp, StatsProvider sp) {
    final leaderboard = sp.getMostWicketsLeaderboard(pp.players);
    return _buildLeaderboardList(leaderboard, pp, sp, 'Wickets');
  }

  Widget _buildLeaderboardList(
    List<Map<String, dynamic>> leaderboard,
    PlayerProvider pp,
    StatsProvider sp,
    String statType,
  ) {
    if (leaderboard.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.trending_up, color: AppTheme.textDarkGrey, size: 48),
            const SizedBox(height: 16),
            Text(
              'No data yet',
              style: AppTheme.headingSmall.copyWith(color: AppTheme.textGrey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: leaderboard.length,
      itemBuilder: (context, index) {
        final entry = leaderboard[index];
        final playerId = entry['playerId'] as String;
        final value = entry['value'] as dynamic;

        // Safely find the player from the provider
        final player = pp.players.firstWhere(
          (p) => p.playerId == playerId,
          orElse: () => pp.players.first,
        );

        final medal = index == 0
            ? '🥇'
            : index == 1
                ? '🥈'
                : index == 2
                    ? '🥉'
                    : '${index + 1}';

        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              // Pass the full player object to the profile screen
              builder: (context) => PlayerProfileScreen(player: player),
            ),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: index < 3
                    ? AppTheme.neonGreen.withValues(alpha: 0.2)
                    : AppTheme.surfaceBg,
              ),
            ),
            child: Row(
              children: [
                // Medal/Rank
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index < 3
                        ? AppTheme.neonGreen.withValues(alpha: 0.12)
                        : AppTheme.surfaceBg,
                  ),
                  child: Center(
                    child: Text(
                      medal,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Avatar & Name
                PlayerAvatar(
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        player.name,
                        style: const TextStyle(
                          color: AppTheme.textWhite,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        player.primaryRole,
                        style: const TextStyle(
                          color: AppTheme.textGrey,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),

                // Stat Value
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.neonGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        value is double
                            ? value.toStringAsFixed(2)
                            : value.toString(),
                        style: const TextStyle(
                          color: AppTheme.neonGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statType,
                        style: const TextStyle(
                          color: AppTheme.textGrey,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}