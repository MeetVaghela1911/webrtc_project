import 'package:equatable/equatable.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a call document in Firestore.
class CallModel extends Equatable {
  final String callId;
  final String callerId;
  final String callerName;
  final String calleeId;
  final String calleeName;
  final String status;
  final String type; // audio | video
  final DateTime? createdAt;
  final DateTime? connectedAt;
  final DateTime? endedAt;
  final String? endedBy;
  final String? endReason;

  const CallModel({
    required this.callId,
    required this.callerId,
    required this.callerName,
    required this.calleeId,
    required this.calleeName,
    required this.status,
    this.type = 'video',
    this.createdAt,
    this.connectedAt,
    this.endedAt,
    this.endedBy,
    this.endReason,
  });

  factory CallModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CallModel(
      callId: doc.id,
      callerId: data['callerId'] as String? ?? '',
      callerName: data['callerName'] as String? ?? '',
      calleeId: data['calleeId'] as String? ?? '',
      calleeName: data['calleeName'] as String? ?? '',
      status: data['status'] as String? ?? 'ended',
      type: data['type'] as String? ?? 'video',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      connectedAt: (data['connectedAt'] as Timestamp?)?.toDate(),
      endedAt: (data['endedAt'] as Timestamp?)?.toDate(),
      endedBy: data['endedBy'] as String?,
      endReason: data['endReason'] as String?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'callerId': callerId,
      'callerName': callerName,
      'calleeId': calleeId,
      'calleeName': calleeName,
      'status': status,
      'type': type,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      if (connectedAt != null) 'connectedAt': Timestamp.fromDate(connectedAt!),
      if (endedAt != null) 'endedAt': Timestamp.fromDate(endedAt!),
      if (endedBy != null) 'endedBy': endedBy,
      if (endReason != null) 'endReason': endReason,
    };
  }

  CallModel copyWith({
    String? status,
    String? type,
    DateTime? connectedAt,
    DateTime? endedAt,
    String? endedBy,
    String? endReason,
  }) {
    return CallModel(
      callId: callId,
      callerId: callerId,
      callerName: callerName,
      calleeId: calleeId,
      calleeName: calleeName,
      status: status ?? this.status,
      type: type ?? this.type,
      createdAt: createdAt,
      connectedAt: connectedAt ?? this.connectedAt,
      endedAt: endedAt ?? this.endedAt,
      endedBy: endedBy ?? this.endedBy,
      endReason: endReason ?? this.endReason,
    );
  }

  @override
  List<Object?> get props => [
        callId,
        callerId,
        callerName,
        calleeId,
        calleeName,
        status,
        type,
        createdAt,
        connectedAt,
        endedAt,
        endedBy,
        endReason,
      ];
}
