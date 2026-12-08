import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_course_app/Features/Home Screen/map_screen.dart';
import 'package:flutter_course_app/Features/Provider/poll_provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

class CreatePollScreen extends StatefulWidget {
  final String currentUserId;
  final String? initialTitle;
  final List<String>? initialOptions;

  const CreatePollScreen({
    super.key,
    required this.currentUserId,
    this.initialTitle,
    this.initialOptions,
  });

  @override
  State<CreatePollScreen> createState() => _CreatePollScreenState();
}

class _CreatePollScreenState extends State<CreatePollScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pollProvider = Provider.of<PollProvider>(context, listen: false);
      pollProvider.resetForm();

      if (widget.initialTitle != null) {
        pollProvider.titleController.text = widget.initialTitle!;
      }
      if (widget.initialOptions != null) {
        for (int i = 0; i < 3 && i < widget.initialOptions!.length; i++) {
          pollProvider.optionNameControllers[i].text =
              widget.initialOptions![i];
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<PollProvider>(builder: (_, pollProvider, child) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Create Poll'),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: Colors.grey.withOpacity(0.2)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      spreadRadius: 1,
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: TextFormField(
                  controller: pollProvider.titleController,
                  decoration: const InputDecoration(labelText: "Poll Title"),
                ),
              ),
              for (int i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.all(10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.2),
                        spreadRadius: 1,
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: pollProvider.optionNameControllers[i],
                          decoration: InputDecoration(
                              labelText: 'Option ${i + 1} Name'),
                        ),
                      ),
                      const SizedBox(width: 15),
                      GestureDetector(
                        onTap: () {
                          pollProvider.pickimage(i);
                        },
                        child: pollProvider.optionImages[i] != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(pollProvider.optionImages[i]!,
                                    width: 50, height: 50, fit: BoxFit.cover),
                              )
                            : Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                height: 50,
                                width: 50,
                                child: const Icon(Icons.image),
                              ),
                      )
                    ],
                  ),
                ),
              const SizedBox(height: 15),
              pollProvider.loader
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.orange))
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orangeAccent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10)),
                              onPressed: () {
                                pollProvider.checkSubmissionPossible(
                                    widget.currentUserId, context);
                              },
                              child: const Text(
                                "Create Poll",
                                style: TextStyle(
                                    fontSize: 14, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orangeAccent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                          ),
                          onPressed: () async {
                            final LatLng? result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const MapScreen(),
                              ),
                            );
                            if (result != null) {
                              pollProvider.latLng =
                                  GeoPoint(result.latitude, result.longitude);
                            }
                          },
                          child: const Text(
                            "Choose Location",
                            style: TextStyle(fontSize: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
            ],
          ),
        ),
      );
    });
  }
}
