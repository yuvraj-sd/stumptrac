import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/providers/match_provider.dart';
import 'package:stumptrac/services/device_service.dart';
import 'package:stumptrac/widgets/match_card.dart';
import 'package:stumptrac/widgets/pulsing_dot.dart';
import 'package:stumptrac/screens/matches/match_setup_page.dart';
import 'package:stumptrac/screens/matches/viewer_scorecard_screen.dart';
import 'package:stumptrac/screens/matches/live_scorer_console.dart';

class MatchesTab extends StatefulWidget {
  const MatchesTab({super.key});

  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab> {
  String? _deviceId;

  @override
void initState() {
  super.initState();
  
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final matchProvider = Provider.of<MatchProvider>(context, listen: false);
    
    matchProvider.listenToLiveMatches();
    matchProvider.loadPastMatches(refresh: true);
  });
}

  // Future<void> _loadDeviceId() async {
  //   _deviceId = await DeviceService.getDeviceId();
  //   if (mounted) setState(() {});
  // }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: Consumer<MatchProvider>(
        builder: (context, matchProvider, _) {
          return RefreshIndicator(
            onRefresh: () => matchProvider.refreshLiveMatches(),
            color: AppTheme.neonGreen,
            child: CustomScrollView(
              slivers: [
              // ─── App Bar ───
              SliverAppBar(
                pinned: true,
                backgroundColor: AppTheme.scaffoldBg,
                title: Row(
                  children: [
                    Icon(Icons.sports_cricket, color: AppTheme.neonGreen, size: 26),
                    const SizedBox(width: 10),
                    const Text(
                      'StumpTrac',
                      style: TextStyle(
                        color: AppTheme.textWhite,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (matchProvider.isRefreshingLive)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: AppTheme.neonGreen,
                            strokeWidth: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              // ═══════════════════════════════════════════
              // ZONE 1: Live Matches
              // ═══════════════════════════════════════════
              SliverToBoxAdapter(
                child: _buildSectionHeader(
                  icon: const PulsingDot(size: 10),
                  title: 'LIVE',
                  subtitle: '${matchProvider.liveMatches.length} active',
                  isLive: true,
                ),
              ),
              if (matchProvider.liveMatches.isEmpty)
                SliverToBoxAdapter(
                  child: _buildEmptyState('No live matches right now', Icons.sports_cricket),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final match = matchProvider.liveMatches[index];
                      return MatchCard(
                        match: match,
                        isLive: true,
                        onTap: () => _onLiveMatchTap(match),
                      );
                    },
                    childCount: matchProvider.liveMatches.length,
                  ),
                ),

              // ═══════════════════════════════════════════
              // ZONE 2: Past Matches
              // ═══════════════════════════════════════════
              SliverToBoxAdapter(
                child: _buildSectionHeader(
                  icon: Icon(Icons.history, color: AppTheme.textGrey, size: 18),
                  title: 'PAST MATCHES',
                  subtitle: '${matchProvider.pastMatches.length} loaded',
                ),
              ),
              if (matchProvider.pastMatches.isEmpty && !matchProvider.isLoadingPast)
                SliverToBoxAdapter(
                  child: _buildEmptyState('No completed matches yet', Icons.emoji_events_outlined),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final match = matchProvider.pastMatches[index];
                      return MatchCard(
                        match: match,
                        isLive: false,
                        onTap: () => _onPastMatchTap(match),
                      );
                    },
                    childCount: matchProvider.pastMatches.length,
                  ),
                ),

              // Load More / No More
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: matchProvider.isLoadingPast
                      ? const Center(
                          child: CircularProgressIndicator(color: AppTheme.neonGreen),
                        )
                      : matchProvider.hasMorePastMatches
                          ? Center(
                              child: TextButton.icon(
                                onPressed: () => matchProvider.loadPastMatches(),
                                icon: const Icon(Icons.expand_more, color: AppTheme.neonGreen),
                                label: Text(
                                  'Load More',
                                  style: AppTheme.bodyText.copyWith(
                                    color: AppTheme.neonGreen,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                          : matchProvider.pastMatches.isNotEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Text(
                                      'No more matches left',
                                      style: AppTheme.caption.copyWith(
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox(),
                ),
              ),

              // Bottom spacing
              const SliverToBoxAdapter(child: SizedBox(height: 80)),
            ],
          ),
        );
      },
      ),

      // ═══════════════════════════════════════════
      // ZONE 3: Start a Match FAB
      // ═══════════════════════════════════════════
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startMatch,
        backgroundColor: AppTheme.neonGreen,
        foregroundColor: AppTheme.scaffoldBg,
        icon: const Icon(Icons.add, size: 22),
        label: const Text(
          'Start a Match',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required Widget icon,
    required String title,
    String? subtitle,
    bool isLive = false,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: isLive ? AppTheme.neonGreen : AppTheme.textWhite,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.0,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Text(
              subtitle,
              style: AppTheme.caption.copyWith(fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.surfaceBg, width: 1),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.textDarkGrey, size: 40),
          const SizedBox(height: 12),
          Text(
            message,
            style: AppTheme.caption.copyWith(fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  void _onLiveMatchTap(dynamic match) {
    if (_deviceId != null && match.creatorDeviceId == _deviceId) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LiveScorerConsole(matchId: match.matchId),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ViewerScorecardScreen(matchId: match.matchId, isLive: true),
        ),
      );
    }
  }

  void _onPastMatchTap(dynamic match) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ViewerScorecardScreen(matchId: match.matchId, isLive: false),
      ),
    );
  }

  void _startMatch() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MatchSetupPage()),
    );
  }
}
