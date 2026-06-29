import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PresenceService {
  final FirebaseDatabase _rtdb = FirebaseDatabase.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  void initializePresence(String userId) {
    final connectedRef = _rtdb.ref('.info/connected');
    final userStatusRef = _rtdb.ref('/status/$userId');

    connectedRef.onValue.listen((event) {
      final isConnected = event.snapshot.value as bool? ?? false;
      if (!isConnected) {
        return;
      }

      // When I disconnect, update the last time I was seen online
      userStatusRef.onDisconnect().set({
        'isOnline': false,
        'lastSeen': ServerValue.timestamp,
      }).then((_) {
        // When I successfully connect, set online status
        userStatusRef.set({
          'isOnline': true,
          'lastSeen': ServerValue.timestamp,
        });

        // Mirror to Firestore for querying
        _firestore.collection('users').doc(userId).update({
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
        });
      });
    });
  }

  void setOffline(String userId) {
    _rtdb.ref('/status/$userId').set({
      'isOnline': false,
      'lastSeen': ServerValue.timestamp,
    });
    
    _firestore.collection('users').doc(userId).update({
      'isOnline': false,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }
}
