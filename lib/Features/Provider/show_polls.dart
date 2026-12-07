import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:page_transition/page_transition.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_course_app/Features/Services/connectivity_service.dart';
import 'package:flutter_course_app/Features/helper/database_helper.dart';
import 'package:flutter_course_app/Features/helper/prefs_helper.dart';
import 'package:flutter_course_app/Features/Home Screen/create_poll_screen.dart';

class PollScreen extends StatefulWidget {
  const PollScreen({super.key});

  @override
  State<PollScreen> createState() => _PollScreenState();
}

class _PollScreenState extends State<PollScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Polls'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'All Polls'),
              Tab(text: 'Posted'),
              Tab(text: 'Voted'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildAllPolls(),
            _buildPostedPolls(),
            _buildVotedPolls(),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            Navigator.push(
              context,
              PageTransition(
                child: CreatePollScreen(
                  currentUserId: _currentUserId,
                ),
                type: PageTransitionType.fade,
              ),
            );
          },
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildAllPolls() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('polls').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No polls available.'));
        }

        final polls = snapshot.data!.docs;
        return ListView.builder(
          itemCount: polls.length,
          itemBuilder: (context, index) {
            final poll = polls[index];
            final data = poll.data() as Map<String, dynamic>;
            return _buildPollCard(poll.id, data,
                isOwner: data['creatorId'] == _currentUserId);
          },
        );
      },
    );
  }

  Widget _buildPostedPolls() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('polls')
          .where('creatorId', isEqualTo: _currentUserId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
              child: Text('You haven\'t posted any polls yet.'));
        }

        final polls = snapshot.data!.docs;
        return ListView.builder(
          itemCount: polls.length,
          itemBuilder: (context, index) {
            final poll = polls[index];
            final data = poll.data() as Map<String, dynamic>;
            return _buildPollCard(poll.id, data, isOwner: true);
          },
        );
      },
    );
  }

  Widget _buildVotedPolls() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('polls').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No voted polls found.'));
        }

        final votedPolls = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final voters = List<String>.from(data['voters'] ?? []);
          return voters.contains(_currentUserId);
        }).toList();

        if (votedPolls.isEmpty) {
          return const Center(
              child: Text('You haven\'t voted on any polls yet.'));
        }

        return ListView.builder(
          itemCount: votedPolls.length,
          itemBuilder: (context, index) {
            final poll = votedPolls[index];
            final data = poll.data() as Map<String, dynamic>;
            return _buildPollCard(poll.id, data,
                isOwner: data['creatorId'] == _currentUserId);
          },
        );
      },
    );
  }

  Widget _buildPollCard(String pollId, Map<String, dynamic> data,
      {required bool isOwner}) {
    final List<dynamic> options = data['options'] ?? [];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    data['title'] ?? data['question'] ?? 'No Title',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                if (isOwner)
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => ShowPolls.deletePoll(pollId, context),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...List.generate(options.length, (optIndex) {
              final option = options[optIndex];
              final String imageUrl = option['imageUrl'] ?? '';
              return ListTile(
                leading: imageUrl.startsWith('http')
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(
                          imageUrl,
                          width: 45,
                          height: 45,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image),
                        ),
                      )
                    : null,
                title: Text(option['name'] ?? option['text'] ?? ''),
                trailing: Text('${option['votes'] ?? 0} votes'),
                onTap: () => ShowPolls.handleVote(
                    pollId, optIndex, context, _currentUserId),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class ShowPolls {
  static const String _bucketName = 'poll_images';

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
          final List<String> filesToDelete = [];

          for (var option in options) {
            final String imageUrl = option['imageUrl'] ?? '';
            if (imageUrl.contains(_bucketName)) {
              final String fileName = Uri.parse(imageUrl).pathSegments.last;
              if (fileName.isNotEmpty) {
                filesToDelete.add(fileName);
              }
            }
          }

          if (filesToDelete.isNotEmpty) {
            await Supabase.instance.client.storage
                .from(_bucketName)
                .remove(filesToDelete);
          }
        }

        await FirebaseFirestore.instance
            .collection('polls')
            .doc(pollId)
            .delete();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Poll and associated images deleted successfully')),
          );
        }
      } else {
        final db = DatabaseHelper();
        await db.insertPollForDeletion(pollId);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'No Internet. Poll will be deleted when you come back online.')),
          );
        }
        await SyncPrefs.setUnsyncedStatus(true);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting poll: $e')),
        );
      }
    }
  }

  static Future<void> handleVote(String pollId, int optionIndex,
      BuildContext context, String currentUserId) async {}
}
