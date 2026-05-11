import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controllers/auth_controller.dart';
import '../controllers/folder_controller.dart';
import 'admin_folder_images_page.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final _nameController = TextEditingController();
  bool _canView = true;
  bool _canUpload = true;
  bool _canDownload = true;
  int _currentIndex = 0;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _createFolder() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      return;
    }
    if (AuthController.instance.currentUser == null) {
      return;
    }

    try {
      await FolderController.instance.createFolder(
        name,
        createdBy: AuthController.instance.currentUser!.uid,
        canView: _canView,
        canUpload: _canUpload,
        canDownload: _canDownload,
      );
      _nameController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Folder created successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Create folder failed: $error')),
      );
    }
  }

  Future<void> _showCreateFolderDialog() async {
    _nameController.clear();
    _canView = true;
    _canUpload = true;
    _canDownload = true;

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Create Folder'),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Folder name',
                        prefixIcon: Icon(Icons.folder_open_rounded),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _canView,
                      title: const Text('Allow view'),
                      subtitle: const Text('Users can see this folder'),
                      onChanged: (value) => setDialogState(() {
                        _canView = value;
                      }),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _canUpload,
                      title: const Text('Allow upload'),
                      subtitle: const Text('Users can request image uploads'),
                      onChanged: (value) => setDialogState(() {
                        _canUpload = value;
                      }),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _canDownload,
                      title: const Text('Allow download'),
                      subtitle: const Text('Users can download approved images'),
                      onChanged: (value) => setDialogState(() {
                        _canDownload = value;
                      }),
                    ),
                  ],
                ),
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _createFolder();
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _OverviewTab(onOpenRequests: () => setState(() => _currentIndex = 2)),
      _FoldersTab(onCreateFolder: _showCreateFolderDialog),
      const _UploadRequestsTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Workspace'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthController.instance.signOut();
            },
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(
          key: ValueKey(_currentIndex),
          child: pages[_currentIndex],
        ),
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: _showCreateFolderDialog,
              icon: const Icon(Icons.create_new_folder_rounded),
              label: const Text('New Folder'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.space_dashboard_outlined),
            selectedIcon: Icon(Icons.space_dashboard_rounded),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_copy_outlined),
            selectedIcon: Icon(Icons.folder_copy_rounded),
            label: 'Folders',
          ),
          NavigationDestination(
            icon: Icon(Icons.cloud_upload_outlined),
            selectedIcon: Icon(Icons.cloud_upload_rounded),
            label: 'Requests',
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.onOpenRequests});

  final VoidCallback onOpenRequests;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FolderController.instance.streamAdminFolders(),
      builder: (context, folderSnapshot) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FolderController.instance.streamPendingRequests(),
          builder: (context, requestSnapshot) {
            final folders = folderSnapshot.data?.docs ?? [];
            final requests = requestSnapshot.data?.docs ?? [];
            final totalViews = folders.fold<int>(
              0,
              (sum, doc) => sum + ((doc.data()['viewCount'] as num?)?.toInt() ?? 0),
            );
            final totalDownloads = folders.fold<int>(
              0,
              (sum, doc) =>
                  sum + ((doc.data()['downloadCount'] as num?)?.toInt() ?? 0),
            );

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Admin overview',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Track folders, approvals, and engagement from one place.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 20),
                Column(
                  children: [
                    _MetricCard(
                      title: 'Folders',
                      value: folders.length.toString(),
                      icon: Icons.folder_open_rounded,
                      color: const Color(0xFF0F4C81),
                    ),
                    const SizedBox(height: 12),
                    _MetricCard(
                      title: 'Pending Requests',
                      value: requests.length.toString(),
                      icon: Icons.pending_actions_rounded,
                      color: const Color(0xFF9C5D00),
                    ),
                    const SizedBox(height: 12),
                    _MetricCard(
                      title: 'Folder Views',
                      value: totalViews.toString(),
                      icon: Icons.visibility_outlined,
                      color: const Color(0xFF0F766E),
                    ),
                    const SizedBox(height: 12),
                    _MetricCard(
                      title: 'Downloads',
                      value: totalDownloads.toString(),
                      icon: Icons.download_rounded,
                      color: const Color(0xFF7C3AED),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Approval queue',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          requests.isEmpty
                              ? 'No pending upload requests right now.'
                              : '${requests.length} request(s) are waiting for review.',
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: onOpenRequests,
                            icon: const Icon(Icons.remove_red_eye_outlined),
                            label: const Text('Review requests'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _FoldersTab extends StatelessWidget {
  const _FoldersTab({required this.onCreateFolder});

  final VoidCallback onCreateFolder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FolderController.instance.streamAdminFolders(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _EmptyState(
            icon: Icons.folder_copy_outlined,
            title: 'No folders yet',
            message:
                'Create your first folder to organize uploads and control permissions.',
            actionLabel: 'Create Folder',
            onAction: onCreateFolder,
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Folders',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Open a folder to manage its approved images and removals.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 18),
            ...snapshot.data!.docs.map((doc) {
              final data = doc.data();
              final permissions = Map<String, dynamic>.from(
                data['permissions'] ?? {},
              );
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AdminFolderImagesPage(
                          folderId: doc.id,
                          folderName: data['name'] as String? ?? 'Folder',
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F0FE),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                Icons.folder_rounded,
                                color: Color(0xFF0F4C81),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['name'] as String? ?? 'Unnamed folder',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Views ${(data['viewCount'] as num?)?.toInt() ?? 0}  •  Downloads ${(data['downloadCount'] as num?)?.toInt() ?? 0}',
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _PermissionChip(
                              label: 'View',
                              enabled: permissions['canView'] == true,
                            ),
                            _PermissionChip(
                              label: 'Upload',
                              enabled: permissions['canUpload'] == true,
                            ),
                            _PermissionChip(
                              label: 'Download',
                              enabled: permissions['canDownload'] == true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text('Tap to manage approved images'),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}

class _UploadRequestsTab extends StatelessWidget {
  const _UploadRequestsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FolderController.instance.streamPendingRequests(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const _EmptyState(
            icon: Icons.cloud_done_outlined,
            title: 'No pending requests',
            message: 'New upload approvals will appear here for review.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Upload Requests',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Open a request to preview the image, verify the user, and approve or reject it.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 18),
            ...snapshot.data!.docs.map(
              (requestDoc) => _UploadRequestCard(requestDoc: requestDoc),
            ),
          ],
        );
      },
    );
  }
}

class _UploadRequestCard extends StatelessWidget {
  const _UploadRequestCard({required this.requestDoc});

  final QueryDocumentSnapshot<Map<String, dynamic>> requestDoc;

  @override
  Widget build(BuildContext context) {
    final data = requestDoc.data();
    final images = (data['images'] as List<dynamic>? ?? [])
        .map((image) => Map<String, dynamic>.from(image as Map))
        .toList();
    final firstImageUrl = images.isNotEmpty
        ? images.first['url'] as String?
        : (data['imageUrls'] as List<dynamic>? ?? []).cast<String?>().firstOrNull;
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    return FutureBuilder<_RequestRelations>(
      future: _RequestRelations.load(
        folderId: data['folderId'] as String?,
        userId: data['userId'] as String?,
      ),
      builder: (context, snapshot) {
        final relations = snapshot.data;
        final folderName = relations?.folderName ?? 'Loading folder...';
        final userLabel =
            relations?.userEmail ?? data['userId'] as String? ?? 'Unknown user';

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _RequestDetailPage(
                    requestId: requestDoc.id,
                    data: data,
                    images: images,
                    folderName:
                        relations?.folderName ?? data['folderId'] as String? ?? 'Folder',
                    userEmail:
                        relations?.userEmail ?? data['userId'] as String? ?? 'Unknown user',
                    userRole: relations?.userRole,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: firstImageUrl == null || firstImageUrl.isEmpty
                          ? Container(
                              color: const Color(0xFFE8EEF8),
                              child: const Icon(Icons.image_not_supported_outlined),
                            )
                          : Image.network(firstImageUrl, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                folderName,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            _StatusBadge(
                              label: (data['status'] as String? ?? 'pending')
                                  .toUpperCase(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          userLabel,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${images.length} image(s) • ${createdAt != null ? DateFormat('dd MMM, hh:mm a').format(createdAt) : 'Unknown time'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        const Text('Tap to review request'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RequestDetailPage extends StatefulWidget {
  const _RequestDetailPage({
    required this.requestId,
    required this.data,
    required this.images,
    required this.folderName,
    required this.userEmail,
    this.userRole,
  });

  final String requestId;
  final Map<String, dynamic> data;
  final List<Map<String, dynamic>> images;
  final String folderName;
  final String userEmail;
  final String? userRole;

  @override
  State<_RequestDetailPage> createState() => _RequestDetailPageState();
}

class _RequestDetailPageState extends State<_RequestDetailPage> {
  bool _processing = false;

  Future<void> _approve() async {
    setState(() => _processing = true);
    try {
      final fallbackUrls =
          (widget.data['imageUrls'] as List<dynamic>? ?? []).cast<String>();
      final images = widget.images.isNotEmpty
          ? widget.images
          : fallbackUrls
              .map(
                (url) => {
                  'url': url,
                  'downloadUrl': url,
                },
              )
              .toList();

      await FolderController.instance.approveRequest(
        widget.requestId,
        widget.data['folderId'] as String,
        images,
        widget.data['userId'] as String,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request approved successfully.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approve failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _reject() async {
    final reason = await _askReason(
      'Reject request',
      'Tell the user why this upload was rejected.',
    );
    if (reason == null || reason.trim().isEmpty) {
      return;
    }

    setState(() => _processing = true);
    try {
      await FolderController.instance.rejectRequest(
        widget.requestId,
        userId: widget.data['userId'] as String,
        folderId: widget.data['folderId'] as String,
        reason: reason,
        imageUrl:
            widget.images.isNotEmpty ? widget.images.first['url'] as String? : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request rejected.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reject failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<String?> _askReason(String title, String helperText) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(helperText),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final createdAt = (widget.data['createdAt'] as Timestamp?)?.toDate();

    return Scaffold(
      appBar: AppBar(title: const Text('Request Review')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.folderName,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Review the uploaded image, confirm the user details, then approve or reject it.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DetailRow(label: 'User', value: widget.userEmail),
                  _DetailRow(label: 'Role', value: widget.userRole ?? 'user'),
                  _DetailRow(
                    label: 'Status',
                    value: widget.data['status'] as String? ?? 'pending',
                  ),
                  _DetailRow(
                    label: 'Created',
                    value: createdAt != null
                        ? DateFormat('dd MMM yyyy, hh:mm a').format(createdAt)
                        : 'Unknown',
                  ),
                  _DetailRow(
                    label: 'Folder ID',
                    value: widget.data['folderId'] as String? ?? '-',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Images',
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          ...widget.images.map(
            (image) => Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((image['url'] as String?)?.isNotEmpty == true)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.network(
                          image['url'] as String,
                          height: 260,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      image['publicId'] as String? ?? 'Uploaded image',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(image['url'] as String? ?? '-'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _processing ? null : _reject,
                icon: const Icon(Icons.close_rounded),
                label: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _processing ? null : _approve,
                icon: _processing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_processing ? 'Processing...' : 'Approve'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestRelations {
  const _RequestRelations({
    this.folderName,
    this.userEmail,
    this.userRole,
  });

  final String? folderName;
  final String? userEmail;
  final String? userRole;

  static Future<_RequestRelations> load({
    required String? folderId,
    required String? userId,
  }) async {
    final folderFuture = folderId == null
        ? Future<DocumentSnapshot<Map<String, dynamic>>?>.value(null)
        : FolderController.instance.folders.doc(folderId).get();
    final userFuture = userId == null
        ? Future<DocumentSnapshot<Map<String, dynamic>>?>.value(null)
        : AuthController.instance.getUserDocument(userId);

    final results = await Future.wait([folderFuture, userFuture]);
    final folderDoc = results[0];
    final userDoc = results[1];
    return _RequestRelations(
      folderName: folderDoc?.data()?['name'] as String?,
      userEmail: userDoc?.data()?['email'] as String?,
      userRole: userDoc?.data()?['role'] as String?,
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title),
                  const SizedBox(height: 6),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionChip extends StatelessWidget {
  const _PermissionChip({
    required this.label,
    required this.enabled,
  });

  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: enabled ? const Color(0xFFE8F6EE) : const Color(0xFFF1F3F8),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.remove_circle_outline,
            size: 18,
            color: enabled ? const Color(0xFF166534) : const Color(0xFF6B7280),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: enabled ? const Color(0xFF166534) : const Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF9A6500),
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: const Color(0xFF6B7280),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8EEF8),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(icon, size: 36, color: const Color(0xFF0F4C81)),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

extension<T> on List<T?> {
  T? get firstOrNull {
    if (isEmpty) return null;
    return first;
  }
}
