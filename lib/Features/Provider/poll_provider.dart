import 'dart:developer';
import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/Services/connectivity_service.dart';
import 'package:flutter_course_app/Features/helper/prefs_helper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helper/database_helper.dart';

class PollProvider extends ChangeNotifier {
  final titleController = TextEditingController();
  List<TextEditingController> optionNameControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final List<File?> optionImages = [null, null, null];
  final ImagePicker _imagePicker = ImagePicker();
  GeoPoint? latLng;
  bool loader = false;
  List<String>? existingImages = [];
  List<dynamic> originalOptions = [];

  static const String _bucketName = 'poll_images';

  PollProvider() {
    startConnectivitySync();
  }

  /// Sube una imagen al bucket de Supabase Storage y retorna su URL pública
  Future<String> _uploadImageToSupabase(
      File file, String pollId, int optionIndex) async {
    final supabase = Supabase.instance.client;
    final String extension = file.path.split('.').last;
    final String fileName =
        '${pollId}_opt_${optionIndex}_${DateTime.now().millisecondsSinceEpoch}.$extension';

    await supabase.storage.from(_bucketName).upload(
          fileName,
          file,
          fileOptions: const FileOptions(upsert: true),
        );

    return supabase.storage.from(_bucketName).getPublicUrl(fileName);
  }

  void startConnectivitySync() {
    final service = ConnectivityService();
    service.internetStatusStream.listen((online) async {
      if (online) {
        await trySyncLocalPolls();
      }
    });
  }

  Future<void> pickimage(int i) async {
    final pickedFile = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 75,
    );
    if (pickedFile != null) {
      optionImages[i] = File(pickedFile.path);
      notifyListeners();
    }
  }

  void resetForm() {
    titleController.clear();
    latLng = null;
    optionNameControllers = [
      TextEditingController(),
      TextEditingController(),
      TextEditingController(),
    ];
    optionImages
      ..clear()
      ..addAll([null, null, null]);
    existingImages?.clear();
    originalOptions.clear();
    notifyListeners();
  }

  void initializePoll(DocumentSnapshot poll) {
    final data = poll.data() as Map<String, dynamic>;
    titleController.text = data['title'] ?? '';
    latLng = data['position'] as GeoPoint?;

    optionNameControllers.clear();
    optionImages.clear();
    existingImages?.clear();

    originalOptions = List<dynamic>.from(data['options'] ?? []);
    for (var option in originalOptions) {
      optionNameControllers.add(TextEditingController(text: option['name']));
      existingImages?.add(option['imageUrl'] ?? '');
      optionImages.add(null);
    }
  }

  Future<void> checkSubmissionPossible(
      String creatorId, BuildContext context) async {
    final isOnline = await ConnectivityService().checkNow();
    if (isOnline) {
      await submitPoll(creatorId, context);
      await SyncPrefs.setUnsyncedStatus(false);
    } else {
      if (!validateForm(context)) return;
      try {
        final optionNames = optionNameControllers.map((e) => e.text).toList();
        final optionFiles = List<File?>.from(optionImages);
        await DatabaseHelper().insertPollWithFiles(
          pollId: generateRandomId(),
          title: titleController.text,
          creatorId: creatorId,
          createdAt: DateTime.now(),
          optionNames: optionNames,
          optionFiles: optionFiles,
        );
        await SyncPrefs.setUnsyncedStatus(true);
        resetForm();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No internet. Poll saved locally')),
        );
        Navigator.pop(context);
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save poll locally')),
        );
      }
    }
  }

  Future<void> trySyncLocalPolls() async {
    final hasUnsynced = await SyncPrefs.hasUnsyncedPolls();
    final isOnline = await ConnectivityService().checkNow();

    if (hasUnsynced && isOnline) {
      final db = DatabaseHelper();
      final localPolls = await db.getAllPolls();

      for (var poll in localPolls) {
        final pollDoc = FirebaseFirestore.instance.collection('polls').doc();
        final pollId = pollDoc.id;
        final title = poll['title'];
        final creatorId = poll['creatorId'];
        final status = poll['status'];
        final totalVotes = poll['total_votes'];
        final options = await db.getOptionsForPoll(poll['id']);

        if (status == 'add') {
          final List<dynamic> firebaseOptions = [];
          for (int i = 0; i < options.length; i++) {
            final option = options[i];
            final name = option['name'];
            final imagePath = option['imageUrl'];
            String imageUrl = '';
            if (imagePath != null && imagePath.isNotEmpty) {
              final imageFile = File(imagePath);
              if (await imageFile.exists()) {
                imageUrl = await _uploadImageToSupabase(imageFile, pollId, i);
              }
            }
            firebaseOptions.add({
              'name': name,
              'imageUrl': imageUrl,
              'votes': option['votes'] ?? 0,
            });
          }

          final dynamic rawCreated = poll['created'] ?? poll['createdAt'];
          final DateTime createdAt = rawCreated is int
              ? DateTime.fromMillisecondsSinceEpoch(rawCreated)
              : (rawCreated is String
                  ? DateTime.parse(rawCreated)
                  : DateTime.now());

          await FirebaseFirestore.instance.collection('polls').doc(pollId).set({
            'pollId': pollId,
            'title': title,
            'creatorId': creatorId,
            'createdAt': createdAt,
            'total_votes': totalVotes,
            'options': firebaseOptions,
          });
        } else if (status == 'update') {
          final List<dynamic> firebaseOptions = [];
          for (int i = 0; i < options.length; i++) {
            final option = options[i];
            final name = option['name'];
            final String imagePath = option['imageUrl'] ?? '';
            String imageData = imagePath;

            if (imagePath.isNotEmpty && !imagePath.startsWith('http')) {
              final imageFile = File(imagePath);
              if (await imageFile.exists()) {
                imageData =
                    await _uploadImageToSupabase(imageFile, poll['id'], i);
              }
            }

            firebaseOptions.add({
              'name': name,
              'imageUrl': imageData,
              'votes': option['votes'] ?? 0,
            });
          }
          await FirebaseFirestore.instance
              .collection('polls')
              .doc(poll['id'])
              .update({'title': title, 'options': firebaseOptions});
        } else if (status == 'delete') {
          await FirebaseFirestore.instance
              .collection('polls')
              .doc(poll['id'])
              .delete();
        }
      }

      for (var poll in localPolls) {
        await db.deletePoll(poll['id']);
      }
      await SyncPrefs.setUnsyncedStatus(false);
    }
  }

  Future<void> submitPoll(String userId, BuildContext context) async {
    if (!validateForm(context)) return;
    loader = true;
    notifyListeners();
    try {
      final pollDoc = FirebaseFirestore.instance.collection('polls').doc();
      final pollId = pollDoc.id;
      final List<dynamic> options = [];

      for (int i = 0; i < 3; i++) {
        String imageUrl = '';
        if (optionImages[i] != null) {
          imageUrl = await _uploadImageToSupabase(optionImages[i]!, pollId, i);
        }
        options.add({
          'name': optionNameControllers[i].text,
          'imageUrl': imageUrl,
          'votes': 0,
        });
      }

      await pollDoc.set({
        'pollId': pollId,
        'title': titleController.text,
        'position': latLng,
        'options': options,
        'createdAt': FieldValue.serverTimestamp(),
        'creatorId': userId,
        'total_votes': 0,
      });

      resetForm();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Poll Created Successfully!")),
      );
      Navigator.pop(context);
    } catch (e) {
      log("Error creating poll: $e");
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to create Poll: $e")),
      );
    } finally {
      loader = false;
      notifyListeners();
    }
  }

  bool validateForm(BuildContext context) {
    if (titleController.text.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Title is required")));
      return false;
    }
    if (latLng == null && originalOptions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Location is required")));
      return false;
    }

    for (int i = 0; i < optionNameControllers.length; i++) {
      if (optionNameControllers[i].text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Option ${i + 1} name is required")),
        );
        return false;
      }

      final bool hasNewImage = optionImages[i] != null;
      final bool hasExistingImage = existingImages != null &&
          i < existingImages!.length &&
          existingImages![i].isNotEmpty;

      if (!hasNewImage && !hasExistingImage) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Please Select an Image for all options"),
          ),
        );
        return false;
      }
    }
    return true;
  }

  static Future<void> featurePoll(String pollId) async {
    var querySnapshot = await FirebaseFirestore.instance
        .collection('polls')
        .where('pollId', isEqualTo: pollId)
        .limit(1)
        .get();
    if (querySnapshot.docs.isNotEmpty) {
      final docRef = querySnapshot.docs.first.reference;
      await docRef.update({
        'isFeatured': true,
        'expirationDate': DateTime.now().add(const Duration(days: 10))
      });
    }
  }

  static Future<void> unfeaturePoll(String pollId) async {
    FirebaseFirestore.instance
        .collection('polls')
        .doc(pollId)
        .update({'isFeatured': false, 'expirationDate': null});
  }

  String generateRandomId([int length = 20]) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final rand = math.Random.secure();
    return List.generate(length, (index) => chars[rand.nextInt(chars.length)])
        .join();
  }

  Future<void> updatePoll(String pollId, BuildContext context) async {
    if (!validateForm(context)) return;
    loader = true;
    notifyListeners();
    final isOnline = await ConnectivityService().checkNow();
    try {
      final List<dynamic> options = [];
      for (int i = 0; i < optionNameControllers.length; i++) {
        String imageData = existingImages?[i] ?? '';
        if (optionImages[i] != null) {
          if (isOnline) {
            imageData =
                await _uploadImageToSupabase(optionImages[i]!, pollId, i);
          } else {
            imageData = optionImages[i]!.path;
          }
        }
        options.add({
          'name': optionNameControllers[i].text,
          'imageUrl': imageData,
          'votes': originalOptions[i]['votes'] ?? 0,
          if (originalOptions[i]['voters'] != null)
            'voters': originalOptions[i]['voters'],
        });
      }

      if (isOnline) {
        await FirebaseFirestore.instance
            .collection('polls')
            .doc(pollId)
            .update({
          'title': titleController.text,
          'position': latLng,
          'options': options,
        });

        resetForm();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Poll updated Successfully!")),
        );
      } else {
        final db = DatabaseHelper();
        await db.updatePollWithOptions(
            pollId, titleController.text, options.cast());
        await SyncPrefs.setUnsyncedStatus(true);
        resetForm();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("No internet. Poll update saved locally")),
        );
      }
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      log("Error editing poll: $e");
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to edit Poll: $e")),
      );
    } finally {
      loader = false;
      notifyListeners();
    }
  }
}
