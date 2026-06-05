import 'package:flutter/material.dart';
import 'package:stumptrac/models/player.dart';
import 'package:stumptrac/services/firestore_service.dart';

class PlayerProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  List<Player> _players = [];
  String _selectedFilter = 'All';
  bool _isLoading = false;

  List<Player> get players => _players;
  String get selectedFilter => _selectedFilter;
  bool get isLoading => _isLoading;

  List<Player> get filteredPlayers {
    if (_selectedFilter == 'All') return _players;
    return _players.where((p) => p.squadGroup == _selectedFilter).toList();
  }

  List<String> get squadGroups {
    final groups = _players.map((p) => p.squadGroup).toSet().toList();
    groups.sort();
    return ['All', ...groups];
  }

  void setFilter(String filter) {
    _selectedFilter = filter;
    notifyListeners();
  }

  void listenToPlayers() {
    _isLoading = true;
    notifyListeners();
    _firestoreService.playersStream().listen((playerList) {
      _players = playerList;
      _isLoading = false;
      notifyListeners();
    });
  }

  Future<void> addPlayer(Player player) async {
    await _firestoreService.addPlayer(player);
  }

  Player? getPlayerById(String id) {
    try {
      return _players.firstWhere((p) => p.playerId == id);
    } catch (_) {
      return null;
    }
  }

  String getPlayerName(String id) {
    return getPlayerById(id)?.name ?? 'Unknown';
  }

  Map<String, Player> get playerMap {
    return {for (var p in _players) p.playerId: p};
  }
}
