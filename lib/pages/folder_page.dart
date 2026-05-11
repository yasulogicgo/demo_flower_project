import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/auth_controller.dart';
import '../controllers/cloudinary_controller.dart';
import '../controllers/folder_controller.dart';

class FolderPage extends StatefulWidget {
  final String folderId;
  final String folderName;
  final bool canUpload;
  final bool canDownload;

  const FolderPage({
    super.key,
    required this.folderId,
    required this.folderName,
    required this.canUpload,
    required this.canDownload,
  });

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  bool _requestLoading = false;

  @override
  void initState() {
    super.initState();
    FolderController.instance.incrementViewCount(widget.folderId);
  }

  Future<void> _requestUpload() async {
    final currentUser = AuthController.instance.currentUser;
    if (currentUser == null) {
      _showMessage('Please sign in again before uploading.');
      return;
    }
    if (!CloudinaryController.instance.isConfigured) {
      _showMessage(
        'Cloudinary is not configured yet. Add CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET first.',
      );
      return;
    }

    setState(() => _requestLoading = true);
    try {
      final picker = ImagePicker();
      final imageFile = await picker.pickImage(source: ImageSource.gallery);
      if (imageFile == null) {
        _showMessage('No image selected.');
        return;
      }

      final uploadedImage = await CloudinaryController.instance.uploadImage(
        imageFile,
        folderId: widget.folderId,
        userId: currentUser.uid,
      );

      await FolderController.instance.requestUpload(
        folderId: widget.folderId,
        userId: currentUser.uid,
        image: uploadedImage.toMap(),
      );
      _showMessage('Image uploaded and sent for admin approval.');
    } catch (error) {
      _showMessage('Upload request failed: $error');
    } finally {
      if (mounted) {
        setState(() => _requestLoading = false);
      }
    }
  }

  Future<void> _downloadImage(String url) async {
    try {
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw StateError('Unable to open the download link.');
      }
      await FolderController.instance.incrementDownloadCount(widget.folderId);
      _showMessage('Download started from Cloudinary.');
    } catch (error) {
      _showMessage('Download failed: $error');
    }
  }

  void _showPreview({
    required BuildContext context,
    required String imageUrl,
    required String title,
    required String downloadUrl,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          builder: (context, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.all(18),
                children: [
                  Center(
                    child: Container(
                      width: 54,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD3DBEA),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 260,
                        color: const Color(0xFFF1F3F8),
                        alignment: Alignment.center,
                        child: const Text('Unable to load this image'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    imageUrl,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  if (widget.canDownload)
                    ElevatedButton.icon(
                      onPressed: () => _downloadImage(downloadUrl),
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Download image'),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.folderName)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FolderController.instance.streamFolderImages(widget.folderId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F4C81), Color(0xFF4E7AC7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.folderName,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.canUpload
                          ? 'Tap the upload button to choose an image and send it for admin approval.'
                          : 'Browse approved images below. Upload is currently disabled for this folder.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FolderFeatureChip(
                          icon: Icons.cloud_upload_rounded,
                          label: widget.canUpload ? 'Uploads enabled' : 'Uploads off',
                        ),
                        _FolderFeatureChip(
                          icon: Icons.download_rounded,
                          label: widget.canDownload
                              ? 'Downloads enabled'
                              : 'Downloads off',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!CloudinaryController.instance.isConfigured &&
                  widget.canUpload) ...[
                const SizedBox(height: 16),
                Card(
                  color: const Color(0xFFFFF4DB),
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Cloudinary is not configured yet. Add CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET before uploading.',
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Approved images',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  Text('${docs.length} items'),
                ],
              ),
              const SizedBox(height: 14),
              if (docs.isEmpty)
                const _FolderEmptyGallery()
              else
                GridView.builder(
                  itemCount: docs.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final imageUrl = data['url'] as String? ?? '';
                    final downloadUrl = data['downloadUrl'] as String? ?? imageUrl;
                    final title = data['publicId'] as String? ?? 'Image';
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: imageUrl.isEmpty
                            ? null
                            : () => _showPreview(
                                  context: context,
                                  imageUrl: imageUrl,
                                  title: title,
                                  downloadUrl: downloadUrl,
                                ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: imageUrl.isEmpty
                                  ? Container(
                                      color: const Color(0xFFF1F3F8),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        size: 32,
                                      ),
                                    )
                                  : Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: const Color(0xFFF1F3F8),
                                        alignment: Alignment.center,
                                        child: const Text('Image unavailable'),
                                      ),
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.open_in_full_rounded,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      const Text('Open'),
                                      const Spacer(),
                                      if (widget.canDownload)
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: const Icon(
                                            Icons.download_rounded,
                                            size: 20,
                                          ),
                                          onPressed: imageUrl.isEmpty
                                              ? null
                                              : () => _downloadImage(downloadUrl),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
      floatingActionButton: widget.canUpload
          ? FloatingActionButton.extended(
              onPressed: _requestLoading ||
                      !CloudinaryController.instance.isConfigured
                  ? null
                  : _requestUpload,
              icon: _requestLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_rounded),
              label: Text(_requestLoading ? 'Uploading...' : 'Upload image'),
            )
          : null,
    );
  }
}

class _FolderFeatureChip extends StatelessWidget {
  const _FolderFeatureChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderEmptyGallery extends StatelessWidget {
  const _FolderEmptyGallery();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFE8EEF8),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.photo_size_select_actual_outlined,
                size: 34,
                color: Color(0xFF0F4C81),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No approved images yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Approved images will appear here after an admin reviews upload requests.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
