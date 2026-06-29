import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a user in the system with presence information.
class UserModel extends Equatable {
  final String userId;
  final String username;
  final bool online;
  final bool inCall;
  final DateTime? lastSeen;

  const UserModel({
    required this.userId,
    required this.username,
    this.online = false,
    this.inCall = false,
    this.lastSeen,
  });

  /// Create from Firestore document.
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      userId: doc.id,
      username: data['displayName'] as String? ?? data['username'] as String? ?? 'Unknown',
      online: data['isOnline'] as bool? ?? data['online'] as bool? ?? false,
      inCall: data['inCall'] as bool? ?? false,
      lastSeen: (data['lastSeen'] as Timestamp?)?.toDate(),
    );
  }

  /// Convert to Firestore document data.
  Map<String, dynamic> toFirestore() {
    return {
      'uid': userId,
      'displayName': username,
      'isOnline': online,
      'inCall': inCall,
      'lastSeen': FieldValue.serverTimestamp(),
    };
  }

  UserModel copyWith({
    String? userId,
    String? username,
    bool? online,
    bool? inCall,
    DateTime? lastSeen,
  }) {
    return UserModel(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      online: online ?? this.online,
      inCall: inCall ?? this.inCall,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }

  @override
  List<Object?> get props => [userId, username, online, inCall, lastSeen];

  @override
  String toString() =>
      'UserModel(userId: $userId, username: $username, online: $online, inCall: $inCall)';
}
