import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/player.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/match_provider.dart';
import 'package:stumptrac/services/device_service.dart';
import 'package:stumptrac/screens/matches/live_scorer_console.dart';

class MatchSetupPage extends StatefulWidget {
  const MatchSetupPage({super.key});

  @override
  State<MatchSetupPage> createState() => _MatchSetupPageState();
}

class _MatchSetupPageState extends State<MatchSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _teamAController = TextEditingController();
  final _teamBController = TextEditingController();

  // Config rules
  int _totalOvers = 20;
  int _maxOversPerBowler = 4;
  int _wideValue = 1;
  int _noBallValue = 1;

  // Toss
  String _tossWinner = '';
  String _tossDecision = 'bat';

  // Squad selection
  final Set<String> _teamASelected = {};
  final Set<String> _teamBSelected = {};

  // Captain selection
  String? _teamACaptain;
  String? _teamBCaptain;

  bool _isSubmitting = false;

  @override
  void dispose() {
    _teamAController.dispose();
    _teamBController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerProvider = context.watch<PlayerProvider>();
    final players = playerProvider.players;

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppTheme.scaffoldBg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: AppTheme.textWhite),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Match Setup'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ─── Team Names ───
              _sectionTitle('TEAM NAMES'),
              const SizedBox(height: 10),
              TextFormField(
                controller: _teamAController,
                style: const TextStyle(color: AppTheme.textWhite),
                decoration: const InputDecoration(
                  labelText: 'Team A Name',
                  prefixIcon: Icon(Icons.group, color: AppTheme.neonGreen),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _teamBController,
                style: const TextStyle(color: AppTheme.textWhite),
                decoration: const InputDecoration(
                  labelText: 'Team B Name',
                  prefixIcon: Icon(Icons.group_outlined, color: AppTheme.neonGreen),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),

              const SizedBox(height: 28),

              // ─── Match Rules ───
              _sectionTitle('MATCH RULES'),
              const SizedBox(height: 10),
              _buildSliderCard('Total Overs', _totalOvers, 1, 50, (v) {
                setState(() {
                  _totalOvers = v;
                  if (_maxOversPerBowler > _totalOvers) {
                    _maxOversPerBowler = _totalOvers;
                  }
                });
              }),
              _buildSliderCard('Max Overs per Bowler', _maxOversPerBowler, 1, _totalOvers, (v) {
                setState(() => _maxOversPerBowler = v);
              }),
              _buildSliderCard('Wide Value (runs)', _wideValue, 1, 3, (v) {
                setState(() => _wideValue = v);
              }),
              _buildSliderCard('No Ball Value (runs)', _noBallValue, 1, 3, (v) {
                setState(() => _noBallValue = v);
              }),

              const SizedBox(height: 28),

              // ─── Toss ───
              _sectionTitle('TOSS'),
              const SizedBox(height: 10),
              _buildTossSelector(),

              const SizedBox(height: 28),

              // ─── Squad Selection ───
              _sectionTitle('SELECT SQUADS'),
              const SizedBox(height: 10),
              if (players.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.cardBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Text(
                      'No players available.\nAdd players in the Players tab first.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textGrey),
                    ),
                  ),
                )
              else ...[
                _buildSquadSelector('Team A Squad', players, _teamASelected, _teamBSelected),
                const SizedBox(height: 16),
                _buildSquadSelector('Team B Squad', players, _teamBSelected, _teamASelected),
              ],

              const SizedBox(height: 28),

              // ─── Captain Selection ───
              if (_teamASelected.isNotEmpty || _teamBSelected.isNotEmpty) ...[
                _sectionTitle('SELECT CAPTAINS'),
                const SizedBox(height: 10),
                if (_teamASelected.isNotEmpty)
                  _buildCaptainDropdown(
                    'Team A Captain',
                    _teamASelected.toList(),
                    _teamACaptain,
                    (v) => setState(() => _teamACaptain = v),
                    playerProvider,
                  ),
                const SizedBox(height: 12),
                if (_teamBSelected.isNotEmpty)
                  _buildCaptainDropdown(
                    'Team B Captain',
                    _teamBSelected.toList(),
                    _teamBCaptain,
                    (v) => setState(() => _teamBCaptain = v),
                    playerProvider,
                  ),
              ],

              const SizedBox(height: 36),

              // ─── Finalize ───
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _finalizeAndStart,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: AppTheme.scaffoldBg,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text('Finalize & Start'),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppTheme.neonGreen,
        fontSize: 13,
        fontWeight: FontWeight.w800,
        letterSpacing: 2.0,
      ),
    );
  }

  Widget _buildSliderCard(String label, int value, int min, int max, Function(int) onChanged) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: AppTheme.bodyText.copyWith(fontSize: 13)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.neonGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$value',
                  style: const TextStyle(
                    color: AppTheme.neonGreen,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: AppTheme.neonGreen,
              inactiveTrackColor: AppTheme.surfaceBg,
              thumbColor: AppTheme.neonGreen,
              overlayColor: AppTheme.neonGreen.withValues(alpha: 0.2),
              trackHeight: 3,
            ),
            child: Slider(
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: (max - min) > 0 ? (max - min).toInt() : null,
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTossSelector() {
    final teamA = _teamAController.text.trim();
    final teamB = _teamBController.text.trim();
    final teams = [
      if (teamA.isNotEmpty) teamA else 'Team A',
      if (teamB.isNotEmpty) teamB else 'Team B',
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Won By', style: AppTheme.caption.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: teams.map((team) {
              final selected = _tossWinner == team;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tossWinner = team),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.neonGreen.withValues(alpha: 0.15) : AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(10),
                      border: selected
                          ? Border.all(color: AppTheme.neonGreen, width: 1.5)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        team,
                        style: TextStyle(
                          color: selected ? AppTheme.neonGreen : AppTheme.textGrey,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text('Decision', style: AppTheme.caption.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: ['bat', 'bowl'].map((decision) {
              final selected = _tossDecision == decision;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _tossDecision = decision),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.neonGreen.withValues(alpha: 0.15) : AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(10),
                      border: selected
                          ? Border.all(color: AppTheme.neonGreen, width: 1.5)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        decision.toUpperCase(),
                        style: TextStyle(
                          color: selected ? AppTheme.neonGreen : AppTheme.textGrey,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSquadSelector(
    String title,
    List<Player> allPlayers,
    Set<String> selected,
    Set<String> otherTeamSelected,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: AppTheme.headingSmall.copyWith(fontSize: 14),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.neonGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${selected.length}',
                  style: const TextStyle(
                    color: AppTheme.neonGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...allPlayers.map((player) {
            final isInOtherTeam = otherTeamSelected.contains(player.playerId);
            final isSelected = selected.contains(player.playerId);
            return CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppTheme.neonGreen,
              checkColor: AppTheme.scaffoldBg,
              title: Text(
                player.name,
                style: TextStyle(
                  color: isInOtherTeam ? AppTheme.textDarkGrey : AppTheme.textWhite,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                '${player.primaryRole} · ${player.squadGroup}',
                style: AppTheme.caption.copyWith(fontSize: 11),
              ),
              value: isSelected,
              onChanged: isInOtherTeam
                  ? null
                  : (val) {
                      setState(() {
                        if (val == true) {
                          selected.add(player.playerId);
                        } else {
                          selected.remove(player.playerId);
                          // Reset captain if removed
                          if (selected == _teamASelected && _teamACaptain == player.playerId) {
                            _teamACaptain = null;
                          }
                          if (selected == _teamBSelected && _teamBCaptain == player.playerId) {
                            _teamBCaptain = null;
                          }
                        }
                      });
                    },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildCaptainDropdown(
    String label,
    List<String> playerIds,
    String? selectedId,
    Function(String?) onChanged,
    PlayerProvider playerProvider,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonFormField<String>(
        initialValue: selectedId,
        decoration: InputDecoration(
          labelText: label,
          border: InputBorder.none,
          labelStyle: AppTheme.caption.copyWith(fontWeight: FontWeight.w600),
        ),
        dropdownColor: AppTheme.cardBg,
        style: const TextStyle(color: AppTheme.textWhite, fontSize: 14),
        items: playerIds.map((id) {
          return DropdownMenuItem(
            value: id,
            child: Text(playerProvider.getPlayerName(id)),
          );
        }).toList(),
        onChanged: onChanged,
        validator: (v) => v == null ? 'Select a captain' : null,
      ),
    );
  }

  Future<void> _finalizeAndStart() async {
    if (!_formKey.currentState!.validate()) return;

    if (_teamASelected.length < 2) {
      _showSnack('Team A needs at least 2 players');
      return;
    }
    if (_teamBSelected.length < 2) {
      _showSnack('Team B needs at least 2 players');
      return;
    }
    if (_tossWinner.isEmpty) {
      _showSnack('Please select toss winner');
      return;
    }
    if (_teamACaptain == null) {
      _showSnack('Please select Team A captain');
      return;
    }
    if (_teamBCaptain == null) {
      _showSnack('Please select Team B captain');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final deviceId = await DeviceService.getDeviceId();
      final teamAName = _teamAController.text.trim();
      final teamBName = _teamBController.text.trim();

      final match = CricketMatch(
        matchId: '',
        dateTimestamp: DateTime.now(),
        matchStatus: 'live',
        teamAName: teamAName,
        teamBName: teamBName,
        teamACaptain: _teamACaptain!,
        teamBCaptain: _teamBCaptain!,
        toss: Toss(wonBy: _tossWinner, decision: _tossDecision),
        configRules: ConfigRules(
          totalOvers: _totalOvers,
          maxOversPerBowler: _maxOversPerBowler,
          wideValue: _wideValue,
          noballValue: _noBallValue,
        ),
        teamAPlayers: _teamASelected.toList(),
        teamBPlayers: _teamBSelected.toList(),
        innings1: Innings(),
        innings2: Innings(),
        creatorDeviceId: deviceId,
      );

      final matchProvider = context.read<MatchProvider>();
      final matchId = await matchProvider.createMatch(match);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => LiveScorerConsole(matchId: matchId),
          ),
        );
      }
    } catch (e) {
      _showSnack('Error creating match: $e');
    }

    if (mounted) setState(() => _isSubmitting = false);
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppTheme.crimsonRed,
      ),
    );
  }
}
