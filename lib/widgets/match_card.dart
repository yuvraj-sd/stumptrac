import 'package:flutter/material.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/widgets/pulsing_dot.dart';
import 'package:provider/provider.dart';

class MatchCard extends StatelessWidget {
  final CricketMatch match;
  final bool isLive;
  final VoidCallback onTap;

  const MatchCard({
    super.key,
    required this.match,
    this.isLive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final playerProvider = context.read<PlayerProvider>();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(16),
          border: isLive
              ? Border.all(color: AppTheme.neonGreen.withValues(alpha: 0.4), width: 1)
              : null,
          boxShadow: [
            BoxShadow(
              color: isLive
                  ? AppTheme.neonGreen.withValues(alpha: 0.08)
                  : Colors.black26,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status row
            Row(
              children: [
                if (isLive) ...[
                  const PulsingDot(size: 8),
                  const SizedBox(width: 6),
                  Text(
                    'LIVE',
                    style: AppTheme.caption.copyWith(
                      color: AppTheme.neonGreen,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                      fontSize: 11,
                    ),
                  ),
                ] else
                  Row(
                    children: [
                      if (match.matchStatus == 'completed')
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: AppTheme.neonGreen.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: Text('COMPLETED', style: AppTheme.caption.copyWith(color: AppTheme.neonGreen, fontWeight: FontWeight.w800, fontSize: 11)),
                        )
                      else if (match.matchStatus == 'abandoned')
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: AppTheme.crimsonRed.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: Text('ABANDONED', style: AppTheme.caption.copyWith(color: AppTheme.crimsonRed, fontWeight: FontWeight.w800, fontSize: 11)),
                        )
                      else if (match.matchStatus == 'incomplete')
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: AppTheme.amberOrange.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                          child: Text('INCOMPLETE', style: AppTheme.caption.copyWith(color: AppTheme.amberOrange, fontWeight: FontWeight.w800, fontSize: 11)),
                        )
                      else
                        Text(
                          match.matchStatus.toUpperCase(),
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.textDarkGrey,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                const Spacer(),
                Text(
                  _formatDate(match.dateTimestamp),
                  style: AppTheme.caption.copyWith(fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Team scores (Includes Super Over logic dynamically)
            _buildTeamRow(
              match.teamAName,
              match.innings1,
              match.superOver?.innings2, // In original code, Team A batted 2nd in super over
              playerProvider.getPlayerName(match.teamACaptain),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Divider(height: 1, color: AppTheme.surfaceBg),
            ),
            _buildTeamRow(
              match.teamBName,
              match.innings2,
              match.superOver?.innings1, // In original code, Team B batted 1st in super over
              playerProvider.getPlayerName(match.teamBCaptain),
            ),

            // Match result banner (Replaces Toss section)
            if (match.matchStatus == 'completed' || match.matchStatus == 'abandoned')
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: match.matchStatus == 'completed' 
                          ? AppTheme.neonGreen.withValues(alpha: 0.08)
                          : AppTheme.crimsonRed.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: match.matchStatus == 'completed'
                            ? AppTheme.neonGreen.withValues(alpha: 0.2)
                            : AppTheme.crimsonRed.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          match.matchStatus == 'completed' ? Icons.emoji_events : Icons.info_outline, 
                          color: match.matchStatus == 'completed' ? AppTheme.neonGreen : AppTheme.crimsonRed, 
                          size: 16
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _getMatchResultText(),
                            style: AppTheme.caption.copyWith(
                              color: match.matchStatus == 'completed' ? AppTheme.neonGreen : AppTheme.crimsonRed,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  bool _isTeamABattingFirst() {
    return (match.toss.wonBy == match.teamAName && match.toss.decision == 'bat') ||
        (match.toss.wonBy == match.teamBName && match.toss.decision == 'bowl');
  }

  // Calculates the match result text safely without relying on a non-existent model field
  String _getMatchResultText() {
    if (match.matchStatus == 'abandoned') return 'Match abandoned';
    if (match.matchStatus == 'incomplete') return 'Match incomplete';

    final teamABattedFirst = _isTeamABattingFirst();
    int runsA = match.innings1.totalRuns;
    int runsB = match.innings2.totalRuns;

    if (match.superOver != null) {
      int soRunsA = match.superOver!.innings2.totalRuns; // Team A
      int soRunsB = match.superOver!.innings1.totalRuns; // Team B
      if (soRunsA > soRunsB) return '${match.teamAName} won the Super Over';
      if (soRunsB > soRunsA) return '${match.teamBName} won the Super Over';
      return 'Match Tied (Super Over Tied)';
    }

    if (runsA > runsB) {
      if (teamABattedFirst) return '${match.teamAName} won by ${runsA - runsB} runs';
      return '${match.teamAName} won the match';
    } else if (runsB > runsA) {
      if (!teamABattedFirst) return '${match.teamBName} won by ${runsB - runsA} runs';
      return '${match.teamBName} won the match';
    } else {
      return 'Match Tied';
    }
  }

  Widget _buildTeamRow(String teamName, Innings innings, Innings? superOverInnings, String captainName) {
    String scoreText = '${innings.totalRuns}/${innings.totalWickets}';
    if (superOverInnings != null) {
      scoreText += ' & ${superOverInnings.totalRuns}/${superOverInnings.totalWickets}';
    }
    
    final oversText = '(${innings.oversDisplay} ov)';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                teamName,
                style: AppTheme.headingSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  scoreText,
                  style: AppTheme.headingSmall.copyWith(fontSize: 18),
                ),
                const SizedBox(width: 4),
                Text(
                  oversText,
                  style: AppTheme.caption.copyWith(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
}