import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/ChatScreens/chat_screen.dart';
import 'package:flutter_course_app/Features/Home%20Screen/create_poll_screen.dart';
import 'package:flutter_course_app/Features/Home%20Screen/edit_poll_screen.dart';
import 'package:flutter_course_app/Features/AuthServices/signin_screen.dart';
import 'package:flutter_course_app/Features/Payments/payment_services.dart';
import 'package:flutter_course_app/Features/Payments/paypal_dialog.dart';
import 'package:flutter_course_app/Features/Provider/poll_provider.dart';
import 'package:page_transition/page_transition.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HomeShowPollScreen extends StatefulWidget {
  const HomeShowPollScreen({super.key});

  @override
  State<HomeShowPollScreen> createState() => _HomeShowPollScreenState();
}

class _HomeShowPollScreenState extends State<HomeShowPollScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _fetchUserLocation();
  }

  void _fetchUserLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _userPosition = Position(
            latitude: 20.9674,
            longitude: -89.5926,
            timestamp: DateTime.now(),
            accuracy: 0,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: 0,
            speedAccuracy: 0,
          );
        });
        return;
      }

      Position? position = await Geolocator.getLastKnownPosition();
      position ??= await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      setState(() {
        _userPosition = position;
      });
    } catch (e) {
      debugPrint('Error fetching location: $e');
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (!mounted) return;
      setState(() {
        _userPosition = lastKnown ??
            Position(
              latitude: 20.9674,
              longitude: -89.5926,
              timestamp: DateTime.now(),
              accuracy: 0,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 0,
              speedAccuracy: 0,
            );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Create Poll"),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'AI Assistant',
              onPressed: () {
                Navigator.push(
                  context,
                  PageTransition(
                    type: PageTransitionType.fade,
                    child: const ChatScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.auto_awesome, color: Colors.deepPurple),
            ),
            IconButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (!context.mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const SigninScreen()),
                  (route) => false,
                );
              },
              icon: const Icon(Icons.settings),
            ),
          ],
          bottom: const TabBar(
            indicatorSize: TabBarIndicatorSize.tab,
            indicatorColor: Colors.orange,
            unselectedLabelColor: Colors.black,
            labelStyle: TextStyle(
              color: Colors.orange,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            tabs: [
              Tab(text: "All"),
              Tab(text: "Posted"),
              Tab(text: "Voted"),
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
                type: PageTransitionType.fade,
                child: CreatePollScreen(currentUserId: _currentUserId),
              ),
            );
          },
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildOptionImage(String imageUrl) {
    if (imageUrl.isEmpty) {
      return const Icon(
        Icons.image_not_supported,
        size: 50,
        color: Colors.grey,
      );
    }
    return Image.network(
      imageUrl,
      height: 50,
      width: 50,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return SizedBox(
          height: 50,
          width: 50,
          child: Center(
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.orange,
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return const Icon(
          Icons.image_not_supported,
          size: 50,
          color: Colors.grey,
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
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: Colors.orange,
            ),
          );
        }
        final polls = snapshot.data!.docs;
        return polls.isEmpty
            ? const Center(
                child: Text(
                  'No Posted Poll Available',
                  style: TextStyle(
                    color: Colors.orange,
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
            : ListView.builder(
                itemCount: polls.length,
                itemBuilder: (context, index) {
                  final poll = polls[index];
                  return _buildPollCard(poll, showFeaturesBtn: true);
                },
              );
      },
    );
  }

  Widget _buildAllPolls() {
    if (_userPosition == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.orange,
        ),
      );
    }
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('polls')
          .where('creatorId', isNotEqualTo: _currentUserId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: Colors.orange,
            ),
          );
        }
        const double maxDistanceInMeters = 5000;
        final allPolls = snapshot.data!.docs;
        final polls = allPolls.where((element) {
          final data = element.data() as Map<String, dynamic>;
          if (data['position'] == null || data['position'] is! GeoPoint) {
            return false;
          }
          final GeoPoint pollPosition = data['position'];
          final double distance = Geolocator.distanceBetween(
              _userPosition!.latitude,
              _userPosition!.longitude,
              pollPosition.latitude,
              pollPosition.longitude);
          return distance <= maxDistanceInMeters;
        }).toList();
        polls.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aFeatured = (aData['isFeatured'] ?? false) ? 1 : 0;
          final bFeatured = (bData['isFeatured'] ?? false) ? 1 : 0;
          return bFeatured.compareTo(aFeatured);
        });
        return polls.isEmpty
            ? const Center(
                child: Text(
                  'No Poll Available',
                  style: TextStyle(
                    color: Colors.orange,
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
            : ListView.builder(
                itemCount: polls.length,
                itemBuilder: (context, index) {
                  final poll = polls[index];
                  return _buildPollCard(poll, showUserVote: true);
                },
              );
      },
    );
  }

  Widget _buildPollCard(DocumentSnapshot poll,
      {bool showUserVote = false, bool showFeaturesBtn = false}) {
    final data = poll.data() as Map<String, dynamic>;
    final options = data['options'] as List<dynamic>;
    final pollId = data['pollId'] ?? poll.id;
    bool isFeatured = data['isFeatured'] ?? false;
    final Timestamp? expirationTimestamp = data['expirationDate'];
    final DateTime? expirationDate = expirationTimestamp?.toDate();
    if (expirationDate != null && !DateTime.now().isBefore(expirationDate)) {
      isFeatured = false;
      PollProvider.unfeaturePoll(pollId);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.3),
              blurRadius: 10,
              spreadRadius: 2,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  isFeatured
                      ? const Icon(Icons.star, color: Colors.orange)
                      : Container(),
                  Expanded(
                    child: Text(
                      data['title'] ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(
                color: Colors.orangeAccent,
                thickness: 1,
                height: 20,
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < options.length; i++) ...[
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        blurRadius: 6,
                        spreadRadius: 1,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: _buildOptionImage(options[i]['imageUrl'] ?? ''),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              options[i]['name'] ?? '',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: (options[i]['votes'] ?? 0.0) / 10,
                              color: Colors.orange,
                              backgroundColor: Colors.grey[300],
                            ),
                            if (showUserVote &&
                                options[i]['voters'] != null &&
                                (options[i]['voters'] as List).contains(
                                  _currentUserId,
                                ))
                              const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'You voted',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 15),
                      if (showUserVote)
                        ElevatedButton(
                          onPressed: () {
                            handleVote(poll.id, i, context, _currentUserId);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orangeAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          child: const Text(
                            'vote',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 5),
              if (!showUserVote)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    showFeaturesBtn && !isFeatured
                        ? TextButton.icon(
                            onPressed: () async {
                              String result = await initiatePaypalPayment(
                                  context, "5.00", "0.00");
                              if (!context.mounted) return;
                              if (result != "failed") {
                                PollProvider.featurePoll(pollId);
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text(
                                            'Congratulations! This poll is now featured')));
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(PaymentServices
                                            .paypalErrorMessage)));
                              }
                            },
                            icon: const Icon(Icons.star_purple500_outlined,
                                color: Colors.orange),
                            label: const Text(
                              'Feature',
                              style:
                                  TextStyle(fontSize: 12, color: Colors.orange),
                            ),
                          )
                        : Container(),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => EditPollScreen(poll: poll),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit, color: Colors.deepOrange),
                      label: const Text(
                        'Edit',
                        style:
                            TextStyle(fontSize: 12, color: Colors.deepOrange),
                      ),
                    ),
                    const SizedBox(width: 5),
                    TextButton.icon(
                      onPressed: () {
                        deletePoll(poll.id, context);
                      },
                      icon: const Icon(Icons.delete, color: Colors.red),
                      label: const Text(
                        'Delete',
                        style: TextStyle(fontSize: 12, color: Colors.red),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVotedPolls() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('polls').snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: Colors.orange,
            ),
          );
        }
        final polls = snapshot.data!.docs;

        final votedPolls = polls.where((poll) {
          final options = poll['options'] as List<dynamic>;
          for (var option in options) {
            if (option['voters'] != null &&
                (option['voters'] as List).contains(_currentUserId)) {
              return true;
            }
          }
          return false;
        }).toList();

        return votedPolls.isEmpty
            ? const Center(
                child: Text(
                  'No Voted Poll Available',
                  style: TextStyle(
                    color: Colors.orange,
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )
            : ListView.builder(
                itemCount: votedPolls.length,
                itemBuilder: (context, index) {
                  final poll = votedPolls[index];
                  return _buildPollCard(poll, showUserVote: true);
                },
              );
      },
    );
  }

  Future<void> deletePoll(String pollId, BuildContext context) async {
    try {
      DocumentSnapshot pollDoc = await FirebaseFirestore.instance
          .collection('polls')
          .doc(pollId)
          .get();
      if (pollDoc.exists) {
        List<dynamic> options = pollDoc['options'] ?? [];
        final List<String> filesToDelete = [];

        for (var option in options) {
          String imageUrl = option['imageUrl'] ?? '';
          if (imageUrl.contains('poll_images')) {
            String fileName = Uri.parse(imageUrl).pathSegments.last;
            if (fileName.isNotEmpty) {
              filesToDelete.add(fileName);
            }
          }
        }

        if (filesToDelete.isNotEmpty) {
          await Supabase.instance.client.storage
              .from('poll_images')
              .remove(filesToDelete);
        }

        await FirebaseFirestore.instance
            .collection('polls')
            .doc(pollId)
            .delete();
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Poll and associated images deleted successfully'),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting poll $e'),
        ),
      );
    }
  }

  Future<void> handleVote(
    String pollId,
    int optionIndex,
    BuildContext context,
    String currentUserId,
  ) async {
    try {
      final pollDoc =
          FirebaseFirestore.instance.collection('polls').doc(pollId);
      final pollSnapshot = await pollDoc.get();
      if (pollSnapshot.exists) {
        final data = pollSnapshot.data() as Map<String, dynamic>;
        final totalVotes = data['total_votes'] ?? 0;
        final options = data['options'] as List<dynamic>;

        for (var option in options) {
          if (option['voters'] != null &&
              (option['voters'] as List).contains(currentUserId)) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('You have already voted')),
            );
            return;
          }
        }

        final voters = List<dynamic>.from(options[optionIndex]['voters'] ?? []);
        voters.add(currentUserId);
        options[optionIndex]['voters'] = voters;

        options[optionIndex]['votes'] =
            (options[optionIndex]['votes'] ?? 0) + 1;

        await pollDoc.update({
          'options': options,
          'total_votes': totalVotes + 1,
        });

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vote submitted successfully'),
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit vote $e')),
      );
    }
  }
}
