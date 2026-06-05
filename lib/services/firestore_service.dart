import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:stumptrac/models/player.dart';
import 'package:stumptrac/models/match_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ═══════════════════════════════════════════
  // PLAYERS
  // ═══════════════════════════════════════════

  CollectionReference get _playersRef => _db.collection('players');

  Future<void> addPlayer(Player player) async {
    await _playersRef.add(player.toMap());
  }

  Stream<List<Player>> playersStream() {
    return _playersRef.snapshots().map((snap) =>
        snap.docs.map((doc) => Player.fromSnapshot(doc)).toList());
  }

  Future<List<Player>> fetchAllPlayers() async {
    final snap = await _playersRef.get();
    return snap.docs.map((doc) => Player.fromSnapshot(doc)).toList();
  }

  Future<Player?> getPlayer(String playerId) async {
    final doc = await _playersRef.doc(playerId).get();
    if (!doc.exists) return null;
    return Player.fromSnapshot(doc);
  }

  // ═══════════════════════════════════════════
  // MATCHES
  // ═══════════════════════════════════════════

  CollectionReference get _matchesRef => _db.collection('matches');

  Future<String> createMatch(CricketMatch match) async {
    final docRef = await _matchesRef.add(match.toMap());
    return docRef.id;
  }

  Future<void> updateMatch(String matchId, Map<String, dynamic> data) async {
    await _matchesRef.doc(matchId).update(data);
  }

  // Explicitly forces root document data sync so real-time home screen cards update
  Future<void> updateInnings(String matchId, int inningsNumber, Innings innings) async {
    final key = inningsNumber == 1 ? 'innings_1' : 'innings_2';
    await _matchesRef.doc(matchId).update({
      key: innings.toMap(),
    });
  }

  Future<void> completeMatch(String matchId) async {
    await _matchesRef.doc(matchId).update({
      'match_status': 'completed',
      'completed_at': FieldValue.serverTimestamp(),
    });
  }

  // Live matches real-time stream query
  Stream<List<CricketMatch>> liveMatchesStream() {
    return _matchesRef
        .where('match_status', isEqualTo: 'live')
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => CricketMatch.fromSnapshot(doc)).toList());
  }

  // Single match stream for live console updates
  Stream<CricketMatch> matchStream(String matchId) {
    return _matchesRef.doc(matchId).snapshots().map(
        (doc) => CricketMatch.fromSnapshot(doc));
  }

  // Past matches with composite index validation fallback
  Future<QuerySnapshot> fetchPastMatches({
    DocumentSnapshot? lastDocument,
    int limit = 3,
  }) async {
    // Include both completed and incomplete matches in past matches
    Query query = _matchesRef
        .where('match_status', whereIn: ['completed', 'incomplete'])
        .orderBy('date_timestamp', descending: true)
        .limit(limit);

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    return await query.get();
  }

  /// Mark a match as incomplete and save a closing timestamp.
  Future<void> markMatchIncomplete(String matchId) async {
    await _matchesRef.doc(matchId).update({
      'match_status': 'incomplete',
      'completed_at': FieldValue.serverTimestamp(),
    });
  }

  // Past matches real-time stream for auto-refresh
  Stream<List<CricketMatch>> pastMatchesStream() {
    return _matchesRef
        .where('match_status', whereIn: ['completed', 'incomplete', 'abandoned'])
        .orderBy('date_timestamp', descending: true)
        .limit(20) // Stream first 20 past matches
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => CricketMatch.fromSnapshot(doc)).toList());
  }

  // Fetch all matches for stats aggregation
  Future<List<CricketMatch>> fetchAllMatches() async {
    final snap = await _matchesRef.get();
    return snap.docs.map((doc) => CricketMatch.fromSnapshot(doc)).toList();
  }
}