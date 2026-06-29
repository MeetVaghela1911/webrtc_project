import 'package:equatable/equatable.dart';

/// Events for the ChatBloc.
abstract class ChatEvent extends Equatable {
  const ChatEvent();

  @override
  List<Object?> get props => [];
}

/// Start listening for chat messages.
class StartChat extends ChatEvent {
  const StartChat();
}

/// Send a text message.
class SendMessage extends ChatEvent {
  final String text;
  const SendMessage(this.text);

  @override
  List<Object?> get props => [text];
}

/// A message was received (from DataChannel or local send).
class MessageReceived extends ChatEvent {
  final dynamic message;
  const MessageReceived(this.message);

  @override
  List<Object?> get props => [message];
}

/// DataChannel state changed.
class DataChannelStateChanged extends ChatEvent {
  final bool isOpen;
  const DataChannelStateChanged(this.isOpen);

  @override
  List<Object?> get props => [isOpen];
}

/// Clear all messages.
class ClearChat extends ChatEvent {
  const ClearChat();
}

/// Mark messages as read (clears unread count).
class MarkMessagesRead extends ChatEvent {
  const MarkMessagesRead();
}
