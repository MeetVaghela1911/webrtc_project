import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/models/chat_message.dart';
import '../../../domain/repositories/call_repository.dart';
import 'chat_event.dart';
import 'chat_state.dart';

/// BLoC managing in-call text chat via WebRTC DataChannel.
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final CallRepository _callRepository;

  StreamSubscription? _chatSubscription;
  StreamSubscription? _dataChannelSubscription;

  ChatBloc({
    required CallRepository callRepository,
  })  : _callRepository = callRepository,
        super(const ChatState()) {
    on<StartChat>(_onStartChat);
    on<SendMessage>(_onSendMessage);
    on<MessageReceived>(_onMessageReceived);
    on<DataChannelStateChanged>(_onDataChannelStateChanged);
    on<ClearChat>(_onClearChat);
    on<MarkMessagesRead>(_onMarkMessagesRead);
  }

  void _onStartChat(StartChat event, Emitter<ChatState> emit) {
    _chatSubscription?.cancel();
    _dataChannelSubscription?.cancel();

    _chatSubscription = _callRepository.chatMessageStream.listen(
      (message) => add(MessageReceived(message)),
    );

    _dataChannelSubscription = _callRepository.dataChannelStateStream.listen(
      (isOpen) => add(DataChannelStateChanged(isOpen)),
    );
  }

  void _onSendMessage(SendMessage event, Emitter<ChatState> emit) {
    if (event.text.trim().isEmpty) return;
    _callRepository.sendChatMessage(event.text.trim());
  }

  void _onMessageReceived(MessageReceived event, Emitter<ChatState> emit) {
    final message = event.message as ChatMessage;
    final updatedMessages = List<ChatMessage>.from(state.messages)
      ..add(message);
    emit(state.copyWith(
      messages: updatedMessages,
      unreadCount: message.isMe ? state.unreadCount : state.unreadCount + 1,
    ));
  }

  void _onDataChannelStateChanged(
    DataChannelStateChanged event,
    Emitter<ChatState> emit,
  ) {
    emit(state.copyWith(isDataChannelOpen: event.isOpen));
  }

  void _onClearChat(ClearChat event, Emitter<ChatState> emit) {
    emit(const ChatState());
  }

  void _onMarkMessagesRead(MarkMessagesRead event, Emitter<ChatState> emit) {
    emit(state.copyWith(unreadCount: 0));
  }

  @override
  Future<void> close() {
    _chatSubscription?.cancel();
    _dataChannelSubscription?.cancel();
    return super.close();
  }
}
