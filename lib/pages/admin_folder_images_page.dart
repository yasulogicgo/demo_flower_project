import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../controllers/auth_controller.dart';
import '../controllers/folder_controller.dart';

class AdminFolderImagesPage extends StatelessWidget {
  const AdminFolderImagesPage({
    super.key,
    required this.folderId,
    required this.folderName,
  });

  final String folderId;
  final String folderName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(folderName)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FolderController.instance.streamFolderImages(folderId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No approved images in this folder.'));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: snapshot.data!.docs.map((doc) {
              final data = doc.data();
              final imageUrl = data['url'] as String? ?? '';
              final uploadedBy = data['uploadedBy'] as String?;
              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
                future: uploadedBy == null
                    ? Future<DocumentSnapshot<Map<String, dynamic>>?>.value(null)
                    : AuthController.instance.getUserDocument(uploadedBy),
                builder: (context, userSnapshot) {
                  final userEmail = userSnapshot.data?.data()?['email'] as String?;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (imageUrl.isNotEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.network(
                                imageUrl,
                                height: 220,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          const SizedBox(height: 12),
                          Text(
                            data['publicId'] as String? ?? 'Approved image',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(userEmail ?? uploadedBy ?? 'Unknown uploader'),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton.icon(
                              onPressed: () => _showRemoveDialog(
                                context,
                                imageId: doc.id,
                                imageLabel:
                                    data['publicId'] as String? ?? 'this image',
                              ),
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: const Text('Remove'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Future<void> _showRemoveDialog(
    BuildContext context, {
    required String imageId,
    required String imageLabel,
  }) async {
    final reasonController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) {
        bool removing = false;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Remove image'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Tell the user why $imageLabel is being removed.'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Removal reason',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: removing ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: removing
                      ? null
                      : () async {
                          final reason = reasonController.text.trim();
                          if (reason.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a removal reason.'),
                              ),
                            );
                            return;
                          }
                          setState(() => removing = true);
                          try {
                            await FolderController.instance.removeApprovedImage(
                              folderId: folderId,
                              imageId: imageId,
                              reason: reason,
                            );
                            if (context.mounted) {
                              Navigator.of(context).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Image removed and user notified.'),
                                ),
                              );
                            }
                          } catch (error) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Remove failed: $error')),
                              );
                            }
                          } finally {
                            if (context.mounted) {
                              setState(() => removing = false);
                            }
                          }
                        },
                  child: Text(removing ? 'Removing...' : 'Remove'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
