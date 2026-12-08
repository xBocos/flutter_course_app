enum MessageSender { user, ai }

class ChatMessage {
  final String? docId;
  final String text;
  final MessageSender sender;
  final DateTime timestamp;
  final String? imageUrl;

  ChatMessage({
    this.docId,
    required this.text,
    required this.sender,
    required this.timestamp,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'text': text,
      'sender': sender.toString().split('.').last,
      'timestamp': timestamp.millisecondsSinceEpoch,
      if (imageUrl != null) 'imageUrl': imageUrl,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawTs = map['timestamp'];
    final DateTime parsedTime = rawTs is int
        ? DateTime.fromMillisecondsSinceEpoch(rawTs)
        : DateTime.tryParse(rawTs?.toString() ?? '') ?? DateTime.now();

    return ChatMessage(
      docId: docId,
      text: (map['text'] ?? '') as String,
      sender: map['sender'] == 'user' ? MessageSender.user : MessageSender.ai,
      timestamp: parsedTime,
      imageUrl: map['imageUrl'] as String?,
    );
  }
}

class ChatConversation {
  final String id;
  final String title;
  final String lastMessage;
  final DateTime updatedAt;

  ChatConversation({
    required this.id,
    required this.title,
    required this.lastMessage,
    required this.updatedAt,
  });

  factory ChatConversation.fromMap(Map<String, dynamic> map, String id) {
    final rawTs = map['updatedAt'];
    final DateTime parsedTime = rawTs is int
        ? DateTime.fromMillisecondsSinceEpoch(rawTs)
        : DateTime.now();

    return ChatConversation(
      id: id,
      title: (map['title'] ?? 'New Chat') as String,
      lastMessage: (map['lastMessage'] ?? '') as String,
      updatedAt: parsedTime,
    );
  }
}
