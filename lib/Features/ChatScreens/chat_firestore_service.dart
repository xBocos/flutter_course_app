import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_course_app/Models/chat_model.dart';

class ChatFirestoreService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError("User is not signed in.");
    return uid;
  }

  CollectionReference get _chatsCol =>
      _firestore.collection('users').doc(_uid).collection('chats');

  CollectionReference _messagesCol(String chatId) =>
      _chatsCol.doc(chatId).collection('messages');

  Future<String> createConversation({required String firstMessage}) async {
    try {
      final title = firstMessage.length > 40
          ? '${firstMessage.substring(0, 40)}...'
          : firstMessage;
      final ref = await _chatsCol.add({
        'title': title,
        'lastMessage': firstMessage,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
      return ref.id;
    } catch (e) {
      log("chatFirestoreService.createConversation error: $e");
      rethrow;
    }
  }

  Future<void> updateConversationMeta({
    required String chatId,
    required String lastMessage,
    required int messageCount,
  }) async {
    try {
      await _chatsCol.doc(chatId).update({
        'lastMessage': lastMessage,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
        'messageCount': messageCount,
      });
    } catch (e) {
      log("ChatFirestoreService.updateConversationMeta error: $e");
    }
  }

  Future<String> saveMessage(String chatId, ChatMessage message) async {
    try {
      final ref = await _messagesCol(chatId).add(message.toMap());
      return ref.id;
    } catch (e) {
      log("ChatFirestoreService.sendMessage error: $e");
      rethrow;
    }
  }

  Stream<List<ChatConversation>> getConversationsStream() {
    return _chatsCol.orderBy('updatedAt', descending: true).snapshots().map(
        (snap) => snap.docs
            .map((doc) => ChatConversation.fromMap(
                doc.data() as Map<String, dynamic>, doc.id))
            .toList());
  }

  Future<List<ChatMessage>> getMessages(String chatId) async {
    try {
      final snap = await _messagesCol(chatId)
          .orderBy('timestamp', descending: false)
          .get();
      return snap.docs
          .map((doc) => ChatMessage.fromMap(doc.data() as Map<String, dynamic>,
              docId: doc.id))
          .toList();
    } catch (e) {
      log("ChatFirestoreService.getMessages error: $e");
      rethrow;
    }
  }

  Future<void> deleteConversation(String chatId) async {
    try {
      final msgs = await _messagesCol(chatId).get();
      final batch = _firestore.batch();
      for (final doc in msgs.docs) {
        batch.delete(doc.reference);
      }
      batch.delete(_chatsCol.doc(chatId));
      await batch.commit();
    } catch (e) {
      log("ChatFirestoreService.deleteConversation error: $e");
      rethrow;
    }
  }
}
