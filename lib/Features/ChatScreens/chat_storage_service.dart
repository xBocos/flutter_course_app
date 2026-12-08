import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

class ChatStorageService {
  final _storage = FirebaseStorage.instance;
  final _auth = FirebaseAuth.instance;
  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError("User is not signed in.");
    return uid;
  }

  Future<String> uploadChatImage({
    required XFile file,
    required String chatId,
  }) async {
    final ext =
        p.extension(file.name).isNotEmpty ? p.extension(file.name) : ".jpg";
    final fileName = "${DateTime.now().millisecondsSinceEpoch}$ext";
    final storagePath = "users/$_uid/chat_images/$chatId/$fileName";
    final ref = _storage.ref(storagePath);

    final metadata = SettableMetadata(contentType: _mimeFromExt(ext));
    await ref.putFile(File(file.path), metadata);
    return await ref.getDownloadURL();
  }

  String _mimeFromExt(String ext) {
    switch (ext.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
