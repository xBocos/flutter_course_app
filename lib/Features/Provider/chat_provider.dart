import 'dart:developer';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/ChatScreens/chat_firestore_service.dart';
import 'package:flutter_course_app/Features/ChatScreens/chat_storage_service.dart';
import 'package:flutter_course_app/Models/chat_model.dart';
import 'package:image_picker/image_picker.dart';

class ParsedPollData {
  final String title;
  final List<String> options;

  ParsedPollData({required this.title, required this.options});
}

class ChatProvider extends ChangeNotifier {
  bool _isloading = false;
  bool get isLoading => _isloading;
  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  String? _currentChildId;
  String? get currentChatId => _currentChildId;

  final ChatFirestoreService _firestoreService = ChatFirestoreService();
  final ChatStorageService _storageService = ChatStorageService();
  late final GenerativeModel _model;
  late ChatSession _chat;

  static final Content _systemInstruction = Content.system(
    'You are the AI assistant for NextPoll. '
    'NextPoll lets users create location-based polls. '
    'Each poll contains: '
    'One question/title '
    'Exactly 3 options '
    'Each option has a name and image '
    'Users nearby can vote. '
    'Creators can edit or delete their polls. '
    'Offline-created polls sync automatically when internet returns. '
    'When asked to create a poll, respond exactly:\n'
    '📋 Poll Title: <title>\n'
    'Option 1: <name>\n'
    'Option 2: <name>\n'
    'Option 3: <name>\n'
    'Keep titles concise and options short. '
    'Do not suggest images. '
    'For all other questions, answer normally and explain the app when asked.',
  );

  Stream<List<ChatConversation>> get conversationsStream =>
      _firestoreService.getConversationsStream();

  ChatProvider() {
    _model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      systemInstruction: _systemInstruction,
    );
    _chat = _model.startChat();
  }

  void startNewChat() {
    _currentChildId = null;
    _messages.clear();
    _chat = _model.startChat();
    notifyListeners();
  }

  List<Content> _buildHistory({int skipLast = 0}) {
    final end = (_messages.length - skipLast).clamp(0, _messages.length);
    return _messages
        .sublist(0, end)
        .where((m) => m.text.isNotEmpty)
        .map((m) => m.sender == MessageSender.user
            ? Content.text(m.text)
            : Content.model([TextPart(m.text)]))
        .toList();
  }

  Future<void> loadConversation(String chatId) async {
    _isloading = true;
    _currentChildId = chatId;
    _messages.clear();
    notifyListeners();

    try {
      final loaded = await _firestoreService.getMessages(chatId);
      _messages.addAll(loaded);
      _chat = _model.startChat(history: _buildHistory());
    } catch (e) {
      log("ChatProvider.loadConversation error: $e");
    } finally {
      _isloading = false;
      notifyListeners();
    }
  }

  Future<void> deleteConversation(String chatId) async {
    await _firestoreService.deleteConversation(chatId);
    if (_currentChildId == chatId) {
      startNewChat();
    }
  }

  ParsedPollData? parsePollFromText(String text) {
    final titleMatch =
        RegExp(r'Poll Title:\s*(.+)', caseSensitive: false).firstMatch(text);
    final opt1Match =
        RegExp(r'Option 1:\s*(.+)', caseSensitive: false).firstMatch(text);
    final opt2Match =
        RegExp(r'Option 2:\s*(.+)', caseSensitive: false).firstMatch(text);
    final opt3Match =
        RegExp(r'Option 3:\s*(.+)', caseSensitive: false).firstMatch(text);

    if (titleMatch != null &&
        opt1Match != null &&
        opt2Match != null &&
        opt3Match != null) {
      return ParsedPollData(
        title: titleMatch.group(1)!.trim(),
        options: [
          opt1Match.group(1)!.trim(),
          opt2Match.group(1)!.trim(),
          opt3Match.group(1)!.trim(),
        ],
      );
    }
    return null;
  }

  String _mimeFromPath(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> sendMessage(String text, {XFile? image}) async {
    if (_currentChildId == null) {
      final firstMessage = text.isNotEmpty ? text : "image";
      try {
        _currentChildId = await _firestoreService.createConversation(
            firstMessage: firstMessage);
      } catch (e) {
        log("ChatProvider: failed to create conversation $e");
        _messages.add(
          ChatMessage(
            text: "Could not start conversation",
            sender: MessageSender.ai,
            timestamp: DateTime.now(),
          ),
        );
        notifyListeners();
        return;
      }
    }
    final chatId = _currentChildId!;

    String? uploadedImageUrl;
    if (image != null) {
      _isloading = true;
      notifyListeners();

      try {
        uploadedImageUrl =
            await _storageService.uploadChatImage(file: image, chatId: chatId);
      } catch (e) {
        _isloading = false;
        _messages.add(
          ChatMessage(
            text: "Image upload failed. Please try again",
            sender: MessageSender.ai,
            timestamp: DateTime.now(),
          ),
        );
        notifyListeners();
        return;
      }
    }
    final userMsg = ChatMessage(
        text: text,
        sender: MessageSender.user,
        timestamp: DateTime.now(),
        imageUrl: uploadedImageUrl);
    _messages.add(userMsg);
    _isloading = true;
    notifyListeners();
    _firestoreService.saveMessage(chatId, userMsg).catchError((e) {
      log("ChatProvider: failed to save user message $e");
      return "ChatProvider: failed to save user message: $e";
    });
    try {
      final parts = <Part>[];
      if (image != null) {
        final bytes = await File(image.path).readAsBytes();
        final mimeType = _mimeFromPath(image.path);
        parts.add(InlineDataPart(mimeType, bytes));
      }

      parts.add(TextPart(text.isNotEmpty ? text : "What is in this image?"));

      GenerateContentResponse response;
      try {
        response = await _chat.sendMessage(Content.multi(parts));
      } catch (e) {
        final errStr = e.toString().toLowerCase();
        if (!errStr.contains('overloaded') &&
            !errStr.contains('no longer available')) {
          rethrow;
        }
        final fallbackModel = FirebaseAI.googleAI().generativeModel(
          model: 'gemini-3.8-flash',
          systemInstruction: _systemInstruction,
        );
        final fallbackChat = fallbackModel.startChat(
          history: _buildHistory(skipLast: 1),
        );
        response = await fallbackChat.sendMessage(Content.multi(parts));
      }

      final reply = response.text ?? "No Response from AI.";

      final aiMsg = ChatMessage(
        text: reply,
        sender: MessageSender.ai,
        timestamp: DateTime.now(),
      );
      _messages.add(aiMsg);
      _firestoreService.saveMessage(chatId, aiMsg).catchError((e) {
        log("ChatProvider: failed to save AI message $e");
        return "ChatProvider: failed to save AI message: $e";
      });
      _firestoreService
          .updateConversationMeta(
              chatId: chatId,
              lastMessage: text.isNotEmpty ? text : "Image",
              messageCount: _messages.length)
          .catchError((e) => log("ChatProvider.sendMessage error: $e"));
    } catch (e) {
      log("ChatProvider.sendMessage error: $e");
      final err = e.toString().toLowerCase();
      final isRateOrBusy = err.contains('quota') ||
          err.contains('429') ||
          err.contains('overloaded') ||
          err.contains('503');
      _messages.add(
        ChatMessage(
          text: isRateOrBusy
              ? "Rate limit reached or server busy. Please wait a few seconds and try again."
              : "Something went wrong",
          sender: MessageSender.ai,
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      _isloading = false;
      notifyListeners();
    }
  }
}
