import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/Services/connectivity_service.dart';
import 'package:flutter_course_app/Features/helper/database_helper.dart';
import 'package:flutter_course_app/Features/helper/prefs_helper.dart';

class ShowPolls {
  static void deletePoll(String pollId, BuildContext context) async {
    try {
      final isOnline = await ConnectivityService().checkNow();
      if (isOnline) {
        DocumentSnapshot pollDoc = await FirebaseFirestore.instance
            .collection('polls')
            .doc(pollId)
            .get();

        if (pollDoc.exists) {
          List<dynamic> options = pollDoc['options'] ?? [];
          for (var option in options) {
            if (option['imageUrl'] != null) {
              String imageUrl = option['imageUrl'];

              String? filePath = Uri.decodeFull(Uri.parse(imageUrl)
                  .pathSegments
                  .lastWhere((segment) => segment.contains('polls'),
                      orElse: () => ''));

              if (filePath != null && filePath.isNotEmpty) {
                await FirebaseStorage.instance.ref(filePath).delete();
              }
            }
          }
        }

        await FirebaseFirestore.instance
            .collection('polls')
            .doc(pollId)
            .delete();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Poll and associated images deleted successfully')),
        );
      } else {
        final db = DatabaseHelper();
        await db.insertPollForDeletion(pollId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'No Internet. Poll will be deleted when you come back online.')),
        );
        await SyncPrefs.setUnsyncedStatus(true);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting poll: $e')),
      );
    }
  }

  static Future<void> handleVote(String pollId, int optionIndex,
      BuildContext context, String currentUserId) async {}
}
