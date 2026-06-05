import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/models/player.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/stats_provider.dart';
import 'package:stumptrac/screens/players/player_profile_screen.dart';

class PlayersTab extends StatelessWidget {
  const PlayersTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Ensure data matrices are loaded cleanly on mounting
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<StatsProvider>(context, listen: false).computeStats();
    });

    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppTheme.cardBg,
        elevation: 0,
        title: const Text(
          'Squad Directory',
          style: TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.w900, letterSpacing: 0.5),
        ),
      ),
      body: Column(
        children: [
          _buildFilterBar(context),
          Expanded(child: _buildPlayerList()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.neonGreen,
        foregroundColor: AppTheme.scaffoldBg,
        onPressed: () => _showAddPlayerModal(context),
        icon: const Icon(Icons.add, size: 20),
        label: const Text('Add Player', style: TextStyle(fontWeight: FontWeight.w900)),
      ),
    );
  }

  Widget _buildFilterBar(BuildContext context) {
    return Consumer<PlayerProvider>(
      builder: (context, pp, _) {
        return Container(
          height: 60,
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            border: Border(bottom: BorderSide(color: AppTheme.surfaceBg.withOpacity(0.5))),
          ),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: pp.squadGroups.length,
            itemBuilder: (context, index) {
              final group = pp.squadGroups[index];
              final isSelected = pp.selectedFilter == group;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(group),
                  selected: isSelected,
                  onSelected: (selected) => pp.setFilter(group),
                  backgroundColor: AppTheme.surfaceBg,
                  selectedColor: AppTheme.neonGreen.withOpacity(0.15),
                  labelStyle: TextStyle(
                    color: isSelected ? AppTheme.neonGreen : AppTheme.textWhite,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    fontSize: 13,
                  ),
                  side: BorderSide(
                    color: isSelected ? AppTheme.neonGreen : Colors.transparent,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildPlayerList() {
    return Consumer2<PlayerProvider, StatsProvider>(
      builder: (context, pp, sp, _) {
        if (pp.isLoading) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.neonGreen));
        }

        final rawPlayers = pp.filteredPlayers;
        if (rawPlayers.isEmpty) {
          return const Center(child: Text('No players found.', style: TextStyle(color: AppTheme.textGrey)));
        }

        // Sort dynamically based on impact performance
        final List<Player> sortedPlayers = List.from(rawPlayers)..sort((a, b) {
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          itemCount: sortedPlayers.length,
          itemBuilder: (context, index) {
            final player = sortedPlayers[index];
            final statsMap = sp.getPlayerStats(player.playerId);
            final double points = ((statsMap['totalRuns'] ?? 0) * 1.5) + ((statsMap['totalWickets'] ?? 0) * 25.0);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.surfaceBg,
                  radius: 20,
                  child: Icon(Icons.person, color: AppTheme.textGrey, size: 22),
                ),
                title: Text(
                  player.name, 
                  style: const TextStyle(color: AppTheme.textWhite, fontWeight: FontWeight.bold, fontSize: 15)
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    '${player.squadGroup} • ${player.primaryRole}', 
                    style: const TextStyle(color: AppTheme.textGrey, fontSize: 12)
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (points > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${points.toStringAsFixed(0)} pts',
                          style: const TextStyle(color: AppTheme.neonGreen, fontSize: 11, fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Icon(Icons.arrow_forward_ios, color: AppTheme.textGrey, size: 14),
                  ],
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PlayerProfileScreen(player: player)),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  void _showAddPlayerModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: AddPlayerForm(), // Correctly resolves context target
      ),
    );
  }
}

// ─── BOTTOM SHEET INPUT FORM CLASS ELEMENT ───
class AddPlayerForm extends StatefulWidget {
  const AddPlayerForm({super.key});

  @override
  State<AddPlayerForm> createState() => _AddPlayerFormState();
}

class _AddPlayerFormState extends State<AddPlayerForm> {
  final _formKey = GlobalKey<FormState>();
  String _name = '';
  String _squadGroup = 'General';
  String _primaryRole = 'Batter';
  String _battingStyle = 'Right-Hand Bat';
  String _bowlingStyle = 'None / Does not bowl';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('ADD NEW PLAYER', style: TextStyle(color: AppTheme.neonGreen, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 2)),
            const SizedBox(height: 24),
            TextFormField(
              decoration: const InputDecoration(labelText: 'Player Name', filled: true, fillColor: AppTheme.surfaceBg),
              style: const TextStyle(color: AppTheme.textWhite),
              validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              onSaved: (v) => _name = v!,
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: _squadGroup,
              decoration: const InputDecoration(labelText: 'Squad Group (e.g. Varsity)', filled: true, fillColor: AppTheme.surfaceBg),
              style: const TextStyle(color: AppTheme.textWhite),
              onSaved: (v) => _squadGroup = v?.isNotEmpty == true ? v! : 'General',
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _primaryRole,
              decoration: const InputDecoration(labelText: 'Primary Role', filled: true, fillColor: AppTheme.surfaceBg),
              dropdownColor: AppTheme.cardBg,
              style: const TextStyle(color: AppTheme.textWhite),
              items: ['Batter', 'Bowler', 'All-Rounder', 'Wicket-Keeper'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setState(() => _primaryRole = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _battingStyle,
              decoration: const InputDecoration(labelText: 'Batting Style', filled: true, fillColor: AppTheme.surfaceBg),
              dropdownColor: AppTheme.cardBg,
              style: const TextStyle(color: AppTheme.textWhite),
              items: ['Right-Hand Bat', 'Left-Hand Bat'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setState(() => _battingStyle = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _bowlingStyle,
              decoration: const InputDecoration(labelText: 'Bowling Style', filled: true, fillColor: AppTheme.surfaceBg),
              dropdownColor: AppTheme.cardBg,
              style: const TextStyle(color: AppTheme.textWhite),
              items: ['None / Does not bowl', 'Right-Arm Fast', 'Right-Arm Spin', 'Left-Arm Fast', 'Left-Arm Spin'].map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
              onChanged: (v) => setState(() => _bowlingStyle = v!),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.neonGreen, foregroundColor: AppTheme.scaffoldBg),
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    _formKey.currentState!.save();
                    final player = Player(
                      playerId: '',
                      name: _name,
                      squadGroup: _squadGroup,
                      primaryRole: _primaryRole,
                      battingStyle: _battingStyle,
                      bowlingStyle: _bowlingStyle,
                    );
                    context.read<PlayerProvider>().addPlayer(player);
                    Navigator.pop(context);
                  }
                },
                child: const Text('SAVE PLAYER', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}