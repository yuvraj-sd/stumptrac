import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart'; 

// Unified package imports to resolve runtime provider type exceptions
import 'package:stumptrac/theme/app_theme.dart';
import 'package:stumptrac/providers/player_provider.dart';
import 'package:stumptrac/providers/match_provider.dart';
import 'package:stumptrac/providers/stats_provider.dart';
import 'package:stumptrac/providers/scoring_provider.dart';
import 'package:stumptrac/screens/matches/matches_tab.dart';
import 'package:stumptrac/screens/stats/stats_tab.dart';
import 'package:stumptrac/screens/players/players_tab.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyDgCFszhcrVApfZCnzkpH5I4SAc93eBdWQ",
        appId: "1:262381382408:web:55c406a43811450a9c1abd",
        messagingSenderId: "262381382408",
        projectId: "stumptrac",
        authDomain: "stumptrac.firebaseapp.com",
        storageBucket: "stumptrac.firebasestorage.app",
      ),
    );
  } else {
    await Firebase.initializeApp();
  }

  // Handle device UUID for creator checks
  final prefs = await SharedPreferences.getInstance();
  String? deviceId = prefs.getString('device_id');
  if (deviceId == null) {
    deviceId = const Uuid().v4();
    await prefs.setString('device_id', deviceId);
  }

  runApp(StumpTracApp(deviceId: deviceId));
}

class StumpTracApp extends StatelessWidget {
  final String deviceId;

  const StumpTracApp({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<String>.value(value: deviceId), // Expose deviceId
        ChangeNotifierProvider(create: (_) => PlayerProvider()..listenToPlayers()),
        ChangeNotifierProvider(create: (_) => MatchProvider()),
        ChangeNotifierProvider(create: (_) => StatsProvider()),
        ChangeNotifierProvider(create: (_) => ScoringProvider()),
      ],
      child: MaterialApp(
        title: 'StumpTrac',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: const AppShell(),
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;

  final List<Widget> _tabs = const [
    MatchesTab(),
    StatsTab(),
    PlayersTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.scaffoldBg,
      body: _tabs[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: AppTheme.cardBg,
        selectedItemColor: AppTheme.neonGreen,
        unselectedItemColor: AppTheme.textGrey,
        currentIndex: _currentIndex,
        onTap: (idx) => setState(() => _currentIndex = idx),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.sports_cricket), label: 'Matches'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Players'),
        ],
      ),
    );
  }
}