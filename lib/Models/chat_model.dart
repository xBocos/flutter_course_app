enum MessageSender { user, ai }

class ChatMessage {
  final String? docId;
  final String text;
  final MessageSender sender;
  final DateTime timestamp;

  ChatMessage({
    this.docId,
    required this.text,
    required this.sender,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'docId': docId,
      'text': text,
      'sender': sender.toString().split('.').last,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map, {String? docId}) {
    return ChatMessage(
      docId: docId,
      text: map['text'] as String,
      sender: map['sender'] == 'user' ? MessageSender.user : MessageSender.ai,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
    );
  }
}
