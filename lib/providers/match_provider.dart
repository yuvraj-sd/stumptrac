import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:stumptrac/models/match_model.dart';
import 'package:stumptrac/services/firestore_service.dart';

class MatchProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  // ─── Live Matches ───
  List<CricketMatch> _liveMatches = [];
  StreamSubscription? _liveSubscription;
  bool _isRefreshingLive = false;

  List<CricketMatch> get liveMatches => _liveMatches;
  bool get isRefreshingLive => _isRefreshingLive;

  Future<void> refreshLiveMatches() async {
    _isRefreshingLive = true;
    notifyListeners();
    
    await Future.delayed(const Duration(milliseconds: 600));
    listenToLiveMatches();
    
    _isRefreshingLive = false;
    notifyListeners();
  }

  void listenToLiveMatches() {
    _liveSubscription?.cancel();
    _liveSubscription = _firestoreService.liveMatchesStream().listen(
      (matches) {
        _liveMatches = matches;
        notifyListeners();
      },
      onError: (error) {
        debugPrint('🚨 Error in live matches stream: $error');
      },
    );
  }

  // ─── Past Matches (Cursor Pagination + Stream) ───
  List<CricketMatch> _pastMatches = [];
  DocumentSnapshot? _lastPastDocument;
  bool _hasMorePastMatches = true;
  bool _isLoadingPast = false;
  StreamSubscription? _pastSubscription;

  List<CricketMatch> get pastMatches => _pastMatches;
  bool get hasMorePastMatches => _hasMorePastMatches;
  bool get isLoadingPast => _isLoadingPast;

  Future<void> loadPastMatches({bool refresh = false}) async {
    if (_isLoadingPast) return;
    if (!_hasMorePastMatches && !refresh) return;

    if (refresh) {
      _pastMatches = [];
      _lastPastDocument = null;
      _hasMorePastMatches = true;
    }

    _isLoadingPast = true;
    notifyListeners();

    try {
      final snap = await _firestoreService.fetchPastMatches(
        lastDocument: _lastPastDocument,
        limit: 5, // Slightly increased limit for better UI experience
      );

      if (snap.docs.isEmpty) {
        _hasMorePastMatches = false;
      } else {
        final newMatches =
            snap.docs.map((doc) => CricketMatch.fromSnapshot(doc)).toList();
        
        if (refresh) {
          _pastMatches = newMatches;
        } else {
          _pastMatches.addAll(newMatches);
        }
        
        _lastPastDocument = snap.docs.last;
        if (snap.docs.length < 5) {
          _hasMorePastMatches = false;
        }
      }
    } catch (e) {
      // ⚠️ THIS WILL NOW PRINT THE CLICKABLE INDEX LINK IN YOUR TERMINAL
      debugPrint('======================================================');
      debugPrint('🚨 CRITICAL FIRESTORE ERROR LOADING PAST MATCHES: $e');
      debugPrint('If this mentions a missing index, click the link above to build it!');
      debugPrint('======================================================');
    }

    _isLoadingPast = false;
    notifyListeners();
    
    // After initial load, listen to stream for live updates
    _listenToPastMatches();
  }

  void _listenToPastMatches() {
    _pastSubscription?.cancel();
    _pastSubscription = _firestoreService.pastMatchesStream().listen(
      (matches) {
        // Update past matches with new stream data (maintains order, auto-updates status)
        _pastMatches = matches;
        notifyListeners();
      },
      onError: (error) {
        debugPrint('🚨 Error in past matches stream: $error');
      },
    );
  }

  // ─── Match Creation ───
  Future<String> createMatch(CricketMatch match) async {
    final matchId = await _firestoreService.createMatch(match);
    return matchId;
  }

  // ─── Cleanup ───
  @override
  void dispose() {
    _liveSubscription?.cancel();
    _pastSubscription?.cancel();
    super.dispose();
  }
}