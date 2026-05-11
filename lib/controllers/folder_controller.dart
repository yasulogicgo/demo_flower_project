import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_controller.dart';

class FolderController {
  FolderController._();

  static final FolderController instance = FolderController._();

  final FirebaseController _firebase = FirebaseController.instance;

  FirebaseFirestore get _firestore => _firebase.firestore;

  CollectionReference<Map<String, dynamic>> get folders =>
      _firestore.collection('folders');

  CollectionReference<Map<String, dynamic>> get uploadRequests =>
      _firestore.collection('uploadRequests');

  CollectionReference<Map<String, dynamic>> get folderImages =>
      _firestore.collection('folderImages');

  CollectionReference<Map<String, dynamic>> userNotifications(String userId) {
    return _firestore.collection('users').doc(userId).collection('notifications');
  }

  Future<void> createFolder(
    String name, {
    bool canView = true,
    bool canUpload = false,
    bool canDownload = false,
    required String createdBy,
  }) async {
    await folders.add({
      'name': name,
      'permissions': {
        'canView': canView,
        'canUpload': canUpload,
        'canDownload': canDownload,
      },
      'createdBy': createdBy,
      'createdAt': FieldValue.serverTimestamp(),
      'viewCount': 0,
      'downloadCount': 0,
    });
  }

  Future<void> updateFolder(
    String folderId,
    Map<String, dynamic> updates,
  ) async {
    await folders.doc(folderId).update(updates);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamViewableFolders() {
    return folders.where('permissions.canView', isEqualTo: true).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamAdminFolders() {
    return folders.orderBy('createdAt', descending: true).snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamPendingRequests() {
    return uploadRequests.where('status', isEqualTo: 'pending').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamFolderImages(
    String folderId,
  ) {
    return folders.doc(folderId).collection('images').snapshots();
  }

  Future<void> requestUpload({
    required String folderId,
    required String userId,
    required Map<String, dynamic> image,
  }) async {
    final imageUrl = image['url'] as String? ?? '';
    await uploadRequests.add({
      'userId': userId,
      'folderId': folderId,
      'images': [image],
      'imageUrls': [imageUrl],
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> approveRequest(
    String requestId,
    String folderId,
    List<Map<String, dynamic>> images,
    String userId,
  ) async {
    final batch = _firestore.batch();
    final requestRef = uploadRequests.doc(requestId);
    batch.update(requestRef, {
      'status': 'approved',
      'approvedAt': FieldValue.serverTimestamp(),
    });

    final folderRef = folders.doc(folderId);
    for (final image in images) {
      final imageRef = folderRef.collection('images').doc();
      batch.set(imageRef, {
        'url': image['url'],
        'publicId': image['publicId'],
        'format': image['format'],
        'downloadUrl': image['downloadUrl'],
        'uploadedBy': userId,
        'folderId': folderId,
        'sourceRequestId': requestId,
        'status': 'approved',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
    await _createNotification(
      userId: userId,
      folderId: folderId,
      imageUrl: images.isNotEmpty ? images.first['url'] as String? : null,
      title: 'Upload approved',
      status: 'approved',
      message:
          'Your image was approved and added to "${await _resolveFolderName(folderId)}".',
    );
  }

  Future<void> rejectRequest(
    String requestId, {
    required String userId,
    required String folderId,
    String? reason,
    String? imageUrl,
  }) async {
    await uploadRequests.doc(requestId).update({
      'status': 'rejected',
      'reviewedAt': FieldValue.serverTimestamp(),
      if (reason != null && reason.trim().isNotEmpty)
        'reviewReason': reason.trim(),
    });
    final folderName = await _resolveFolderName(folderId);
    await _createNotification(
      userId: userId,
      folderId: folderId,
      imageUrl: imageUrl,
      title: 'Upload rejected',
      status: 'rejected',
      reason: reason,
      message: reason != null && reason.trim().isNotEmpty
          ? 'Your upload request for "$folderName" was rejected. Reason: ${reason.trim()}'
          : 'Your upload request for "$folderName" was rejected.',
    );
  }

  Future<void> removeApprovedImage({
    required String folderId,
    required String imageId,
    required String reason,
  }) async {
    final imageRef = folders.doc(folderId).collection('images').doc(imageId);
    final imageSnapshot = await imageRef.get();
    final imageData = imageSnapshot.data();
    if (imageData == null) {
      throw StateError('Image not found.');
    }

    await imageRef.delete();

    final userId = imageData['uploadedBy'] as String?;
    if (userId == null || userId.isEmpty) {
      return;
    }

    await _createNotification(
      userId: userId,
      folderId: folderId,
      imageUrl: imageData['url'] as String?,
      title: 'Image removed',
      status: 'removed',
      reason: reason,
      message:
          'Your approved image was removed from "${await _resolveFolderName(folderId)}". Reason: $reason',
    );
  }

  Future<void> incrementViewCount(String folderId) async {
    await folders.doc(folderId).update({'viewCount': FieldValue.increment(1)});
  }

  Future<void> incrementDownloadCount(String folderId) async {
    await folders.doc(folderId).update({
      'downloadCount': FieldValue.increment(1),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserNotifications(
    String userId,
  ) {
    return userNotifications(userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> _createNotification({
    required String userId,
    required String folderId,
    required String title,
    required String status,
    required String message,
    String? imageUrl,
    String? reason,
  }) async {
    await userNotifications(userId).add({
      'title': title,
      'status': status,
      'message': message,
      'folderId': folderId,
      'folderName': await _resolveFolderName(folderId),
      'imageUrl': imageUrl,
      'reason': reason,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> _resolveFolderName(String folderId) async {
    final folderSnapshot = await folders.doc(folderId).get();
    return folderSnapshot.data()?['name'] as String? ?? 'Folder';
  }
}
