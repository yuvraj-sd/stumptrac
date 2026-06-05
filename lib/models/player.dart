import 'package:cloud_firestore/cloud_firestore.dart';

class Player {
  final String playerId;
  final String name;
  final String squadGroup;
  final String primaryRole;
  final String battingStyle;
  final String bowlingStyle;

  Player({
    required this.playerId,
    required this.name,
    required this.squadGroup,
    required this.primaryRole,
    required this.battingStyle,
    required this.bowlingStyle,
  });

  factory Player.fromMap(String id, Map<String, dynamic> data) {
    return Player(
      playerId: id,
      name: data['name'] ?? '',
      squadGroup: data['squad_group'] ?? 'General',
      primaryRole: data['primary_role'] ?? 'Batter',
      battingStyle: data['batting_style'] ?? 'Right-Hand Bat',
      bowlingStyle: data['bowling_style'] ?? 'None / Does not bowl',
    );
  }

  factory Player.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Player.fromMap(doc.id, data);
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'squad_group': squadGroup,
      'primary_role': primaryRole,
      'batting_style': battingStyle,
      'bowling_style': bowlingStyle,
    };
  }

  static const List<String> squadGroups = [
    'General',
    'Varsity',
    'Class 12',
    'Class 11',
    'Casual Friends',
  ];

  static const List<String> roles = [
    'Batter',
    'Bowler',
    'All-Rounder',
    'Wicket-Keeper',
  ];

  static const List<String> battingStyles = [
    'Right-Hand Bat',
    'Left-Hand Bat',
  ];

  static const List<String> bowlingStyles = [
    'Right-Arm',
    'Left-Arm',
  ];
}
