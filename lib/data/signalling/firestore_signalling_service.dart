import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/constants.dart';
import '../../domain/models/call_model.dart';
import '../../domain/models/user_model.dart';

// Handles all our Firestore-based signalling for WebRTC calls.
// Basically just pushing SDPs and ICE candidates back and forth via subcollections.
// 
// Firestore structure:
// users/{userId} - presence tracking
// calls/{callId} - call metadata + SDP offer/answer
//   └── signalling/{id} - ICE candidates and SDPs mixed together
class FirestoreSignallingService {
  final FirebaseFirestore _firestore;

  // Subscriptions for cleanup
  StreamSubscription? _incomingCallSubscription;
  StreamSubscription? _callDocSubscription;
  StreamSubscription? _candidatesSubscription;

  FirestoreSignallingService({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  // ─── User Presence ───────────────────────────────────────────────

  // Register a user and set them online.
  Future<void> registerUser(String userId, String username) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .set({
          'username': username,
          'online': true,
          'inCall': false,
          'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // Set user offline (usually called on app close or logout).
  Future<void> setUserOffline(String userId) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({
      'online': false,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  // Mark user as in-call so they don't get double-rung.
  Future<void> setUserInCall(String userId, bool inCall) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({
      'inCall': inCall,
    });
  }

  // Bump the heartbeat timestamp to keep the user marked as online.
  Future<void> updateHeartbeat(String userId) async {
    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(userId)
        .update({
      'online': true,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  // Stream all online users so we can build the lobby screen .
  Stream<List<UserModel>> watchUsers(String myUserId) {
    return _firestore
        .collection(AppConstants.usersCollection)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .where((doc) => doc.id != myUserId)
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    });
  }

  // ─── Call Signalling ─────────────────────────────────────────────

  // Create the main call doc first, then drop the SDP offer into the subcollection so the receiver picks it up.
  Future<String> createCall({
    required String callId,
    required String callerId,
    required String callerName,
    required String calleeId,
    required String calleeName,
    required bool isVideoCall,
    required RTCSessionDescription offer,
  }) async {
    // 1. Create main call document
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .set({
      'callerId': callerId,
      'callerName': callerName,
      'calleeId': calleeId,
      'calleeName': calleeName,
      'status': 'ringing',
      'type': isVideoCall ? 'video' : 'audio',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 2. Write offer to signalling subcollection
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .add({
      'type': 'offer',
      'senderId': callerId,
      'payload': {
        'sdp': offer.sdp,
        'sdpType': offer.type,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });

    return callId;
  }

  // Pull the SDP offer from the signalling subcollection.
  Future<RTCSessionDescription?> getCallOffer(String callId) async {
    final query = await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .where('type', isEqualTo: 'offer')
        .limit(1)
        .get();

    if (query.docs.isNotEmpty) {
      final payload = query.docs.first.data()['payload'] as Map<String, dynamic>;
      return RTCSessionDescription(
        payload['sdp'] as String,
        payload['sdpType'] as String,
      );
    }
    return null;
  }

  // Drop the SDP answer into the signalling subcollection.
  Future<void> sendCallAnswer({
    required String callId,
    required String calleeId,
    required RTCSessionDescription answer,
  }) async {
    // 1. Update main document status
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .update({
      'status': 'connecting',
      'connectedAt': FieldValue.serverTimestamp(),
    });

    // 2. Write answer to signalling subcollection
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .add({
      'type': 'answer',
      'senderId': calleeId,
      'payload': {
        'sdp': answer.sdp,
        'sdpType': answer.type,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Push an ICE candidate to the signalling subcollection.
  Future<void> addIceCandidate({
    required String callId,
    required String senderId,
    required RTCIceCandidate candidate,
  }) async {
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .add({
      'type': 'ice-candidate',
      'senderId': senderId,
      'payload': {
        'candidate': candidate.candidate,
        'sdpMid': candidate.sdpMid,
        'sdpMLineIndex': candidate.sdpMLineIndex,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Listen for remote signalling data (answers and ICE candidates) coming from the other peer.
  StreamSubscription listenForSignalling({
    required String callId,
    required String myUserId,
    void Function(RTCSessionDescription)? onAnswer,
    required void Function(RTCIceCandidate) onCandidate,
  }) {
    _candidatesSubscription = _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .where('senderId', isNotEqualTo: myUserId)
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data()!;
          final type = data['type'] as String?;
          final payload = data['payload'] as Map<String, dynamic>?;

          if (payload == null) continue;

          if (type == 'answer' && onAnswer != null) {
            onAnswer(RTCSessionDescription(
              payload['sdp'] as String,
              payload['sdpType'] as String,
            ));
          } else if (type == 'ice-candidate') {
            onCandidate(RTCIceCandidate(
              payload['candidate'] as String?,
              payload['sdpMid'] as String?,
              payload['sdpMLineIndex'] as int?,
            ));
          }
        }
      }
    });

    return _candidatesSubscription!;
  }

  // Listen for incoming calls where we are the callee and the status is 'ringing'.
  StreamSubscription listenForIncomingCalls({
    required String userId,
    required void Function(CallModel) onIncomingCall,
  }) {
    _incomingCallSubscription = _firestore
        .collection(AppConstants.callsCollection)
        .where('calleeId', isEqualTo: userId)
        .where('status', isEqualTo: 'ringing')
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          onIncomingCall(CallModel.fromFirestore(change.doc));
        }
      }
    });

    return _incomingCallSubscription!;
  }

  // Keep an ear on the main call document to catch status changes (like 'declined' or 'ended').
  StreamSubscription listenForCallUpdates({
    required String callId,
    required void Function(CallModel) onUpdate,
  }) {
    bool hasExisted = false;
    _callDocSubscription = _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        hasExisted = true;
        onUpdate(CallModel.fromFirestore(snapshot));
      } else if (hasExisted) {
        // If the document is deleted after it existed, treat the call as ended
        onUpdate(CallModel(
          callId: callId,
          callerId: '',
          callerName: '',
          calleeId: '',
          calleeName: '',
          status: 'ended',
        ));
      }
    });

    return _callDocSubscription!;
  }

  // Decline an incoming call.
  Future<void> declineCall(String callId, String myUserId) async {
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .update({
      'status': 'declined',
      'endedAt': FieldValue.serverTimestamp(),
      'endedBy': myUserId,
      'endReason': 'declined',
    });
  }

  // Hang up an active call.
  Future<void> endCall(String callId, String myUserId, {String reason = 'user_ended'}) async {
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .update({
      'status': 'ended',
      'endedAt': FieldValue.serverTimestamp(),
      'endedBy': myUserId,
      'endReason': reason,
    });
  }

  // Force update the call status directly (used for transitioning states).
  Future<void> updateCallStatus(String callId, String status) async {
    try {
      await _firestore.collection(AppConstants.callsCollection).doc(callId).update({
        'status': status,
      });
    } catch (e) {
      debugPrint('Error updating call status: $e');
    }
  }

  // Nuke the call data so we don't leave zombie docs in Firestore.
  Future<void> cleanupCall(String callId) async {
    // Delete all signalling documents
    final signallingDocs = await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .collection(AppConstants.signallingCollection)
        .get();
    
    for (final doc in signallingDocs.docs) {
      await doc.reference.delete();
    }

    // Delete call document
    await _firestore
        .collection(AppConstants.callsCollection)
        .doc(callId)
        .delete();
  }

  // Kill subscriptions for a specific call so we stop listening when it's over.
  void cleanupCallSubscriptions() {
    _callDocSubscription?.cancel();
    _callDocSubscription = null;
    _candidatesSubscription?.cancel();
    _candidatesSubscription = null;
  }

  // Kill all active listeners entirely.
  void dispose() {
    _incomingCallSubscription?.cancel();
    _incomingCallSubscription = null;
    cleanupCallSubscriptions();
  }
}
