import 'package:flutter/material.dart';
import 'package:flutter_course_app/Models/chat_model.dart';

class ChatProvider extends ChangeNotifier {
  bool _isloading = false;
  bool get isLoading => _isloading;
  final List<ChatMessage> _messages = [];
  List<ChatMessage> get messages => List.unmodifiable(_messages);
}
