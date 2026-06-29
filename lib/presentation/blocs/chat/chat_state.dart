import 'package:equatable/equatable.dart';

import '../../../domain/models/chat_message.dart';

/// States for the ChatBloc.
class ChatState extends Equatable {
  final List<ChatMessage> messages;
  final bool isDataChannelOpen;
  final int unreadCount;

  const ChatState({
    this.messages = const [],
    this.isDataChannelOpen = false,
    this.unreadCount = 0,
  });

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isDataChannelOpen,
    int? unreadCount,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isDataChannelOpen: isDataChannelOpen ?? this.isDataChannelOpen,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  @override
  List<Object?> get props => [messages, isDataChannelOpen, unreadCount];
}
