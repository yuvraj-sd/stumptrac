import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/player.dart';
import 'package:stumptrac/providers/stats_provider.dart';
import 'package:stumptrac/widgets/player_avatar.dart';

class PlayerProfileScreen extends StatelessWidget {
  final Player player;

  const PlayerProfileScreen({
    super.key,
    required this.player,
  });

  @override
  Widget build(BuildContext context) {
    // Keep internal values populated on build execution
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StatsProvider>(context, listen: false).computeStats();
    });

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppTheme.scaffoldBg,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'PLAYER PROFILE',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 2.0,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite, size: 18),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Consumer<StatsProvider>(
        builder: (context, statsProvider, _) {
          // Extract structural models & map data types safely
          final battingMap = statsProvider.getPlayerBattingStats(player.playerId);
          final bowlingMap = statsProvider.getPlayerBowlingStats(player.playerId);
          final rawMap = statsProvider.getPlayerStats(player.playerId);

          // Compute matching dynamic layout impact points ranking metrics
          final int totalRuns = rawMap['totalRuns'] ?? 0;
          final int totalWickets = rawMap['totalWickets'] ?? 0;
          final double impactPoints = (totalRuns * 1.5) + (totalWickets * 25.0);

          return SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── HERO USER PROFILE CARD BLOCK ───
                  _buildPremiumIdentityHeader(impactPoints),
                  const SizedBox(height: 24),

                  // ─── BATTING PERFORMANCE BLOCK ───
                  _buildSectionHeader('BATTING PERFORMANCE', Icons.sports_cricket),
                  _buildCleanBattingMatrix(battingMap, rawMap),
                  const SizedBox(height: 24),

                  // ─── BOWLING PERFORMANCE BLOCK ───
                  _buildSectionHeader('BOWLING PERFORMANCE', Icons.blur_on_rounded),
                  _buildCleanBowlingMatrix(bowlingMap, rawMap),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.neonGreen, size: 16),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.neonGreen,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumIdentityHeader(double impactPoints) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.surfaceBg.withOpacity(0.4)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              PlayerAvatar(size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textWhite,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.neonGreen.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            player.squadGroup.toUpperCase(),
                            style: const TextStyle(
                              color: AppTheme.neonGreen,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          player.primaryRole,
                          style: const TextStyle(
                            color: AppTheme.textGrey,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(color: AppTheme.surfaceBg, height: 1),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMetaStyleColumn('BATTING STYLE', player.battingStyle),
              _buildMetaStyleColumn(
                'BOWLING STYLE',
                player.bowlingStyle == 'None / Does not bowl' ? 'N/A' : player.bowlingStyle,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'IMPACT',
                    style: TextStyle(
                      color: AppTheme.textGrey,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${impactPoints.toStringAsFixed(0)} PTS',
                    style: const TextStyle(color: Color(0xFF00BFA5), fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ],
              )
            ],
          )
        ],
      ),
    );
  }

  Widget _buildMetaStyleColumn(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppTheme.textGrey, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(color: AppTheme.textWhite, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildCleanBattingMatrix(dynamic b, Map<String, dynamic> raw) {
    // Unified extraction checks linking object formats and map fallbacks
    final String matches = '${raw['matchesPlayed'] ?? b?.matchesPlayed ?? 0}';
    final String innings = '${b?.inningsBatted ?? raw['inningsBatted'] ?? raw['matchesPlayed'] ?? 0}';
    final String runs = '${raw['totalRuns'] ?? b?.totalRuns ?? 0}';
    
    final double avgVal = (raw['battingAverage'] ?? b?.battingAverage ?? 0.0).toDouble();
    final double srVal = (raw['strikeRate'] ?? b?.strikeRate ?? 0.0).toDouble();
    
    final String avg = avgVal > 0 ? avgVal.toStringAsFixed(1) : '—';
    final String sr = srVal > 0 ? srVal.toStringAsFixed(1) : '—';
    final String hs = '${raw['highestScore'] ?? b?.highestScoreDisplay ?? 0}';

    final String fours = '${b?.totalFours ?? 0}';
    final String sixes = '${b?.totalSixes ?? 0}';
    final String balls = '${b?.totalBallsFaced ?? 0}';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.surfaceBg.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          _buildMetricRow([
            _cell('MATCHES', matches),
            _cell('INNINGS', innings),
            _cell('TOTAL RUNS', runs, highlightColor: AppTheme.textWhite),
          ]),
          const Divider(color: AppTheme.surfaceBg, height: 1),
          _buildMetricRow([
            _cell('AVERAGE', avg),
            _cell('STRIKE RATE', sr),
            _cell('HIGHEST SCORE', hs),
          ]),
          const Divider(color: AppTheme.surfaceBg, height: 1),
          _buildMetricRow([
            _cell('FOURS (4S)', fours, color: AppTheme.electricCyan),
            _cell('SIXES (6S)', sixes, color: AppTheme.electricCyan),
            _cell('BALLS FACED', balls),
          ]),
        ],
      ),
    );
  }

  Widget _buildCleanBowlingMatrix(dynamic b, Map<String, dynamic> raw) {
    // Unified fallback bindings matching structural matrix specs
    final String overs = b?.oversDisplay ?? '0.0';
    final String maidens = '${b?.totalMaidens ?? 0}';
    final String wickets = '${raw['totalWickets'] ?? b?.totalWickets ?? 0}';

    final double econVal = (b?.economy ?? 0.0).toDouble();
    final double bowlAvgVal = (b?.bowlingAverage ?? 0.0).toDouble();

    final String econ = econVal > 0 ? econVal.toStringAsFixed(2) : '—';
    final String bowlAvg = bowlAvgVal > 0 ? bowlAvgVal.toStringAsFixed(1) : '—';
    final String runsConceded = '${b?.totalRunsConceded ?? 0}';

    final String dots = '${b?.totalDotBalls ?? 0}';
    final String bbi = b?.bestBowlingFigures ?? '0/0';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.surfaceBg.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          _buildMetricRow([
            _cell('OVERS', overs),
            _cell('MAIDENS', maidens),
            _cell('WICKETS', wickets, highlightColor: AppTheme.crimsonRed),
          ]),
          const Divider(color: AppTheme.surfaceBg, height: 1),
          _buildMetricRow([
            _cell('ECONOMY', econ),
            _cell('AVERAGE', bowlAvg),
            _cell('RUNS CONCEDED', runsConceded),
          ]),
          const Divider(color: AppTheme.surfaceBg, height: 1),
          _buildMetricRow([
            _cell('DOT BALLS', dots, color: AppTheme.neonGreen),
            _cell('BEST FIGURES', bbi),
            const Expanded(child: SizedBox.shrink()), // Keeps perfect grid alignment asymmetry for row 3
          ]),
        ],
      ),
    );
  }

  Widget _buildMetricRow(List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: children,
      ),
    );
  }

  Widget _cell(String label, String value, {Color? color, Color? highlightColor}) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppTheme.textGrey, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              color: color ?? highlightColor ?? AppTheme.textWhite,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}