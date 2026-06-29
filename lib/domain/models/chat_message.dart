import 'package:equatable/equatable.dart';

/// A text message exchanged during a call via WebRTC DataChannel.
class ChatMessage extends Equatable {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool isMe;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.isMe = false,
  });

  /// Create from a DataChannel JSON message.
  factory ChatMessage.fromJson(Map<String, dynamic> json, String myUserId) {
    return ChatMessage(
      id: json['id'] as String,
      senderId: json['senderId'] as String,
      senderName: json['senderName'] as String,
      text: json['text'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      isMe: json['senderId'] == myUserId,
    );
  }

  /// Serialize to JSON for sending over DataChannel.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  ChatMessage copyWith({bool? isMe}) {
    return ChatMessage(
      id: id,
      senderId: senderId,
      senderName: senderName,
      text: text,
      timestamp: timestamp,
      isMe: isMe ?? this.isMe,
    );
  }

  @override
  List<Object?> get props =>
      [id, senderId, senderName, text, timestamp, isMe];
}
