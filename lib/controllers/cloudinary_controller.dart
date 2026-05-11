import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryController {
  CloudinaryController._();

  static final CloudinaryController instance = CloudinaryController._();

  static const String _cloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'dnt7oftx8',
  );
  static const String _uploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'demo_images',
  );

  bool get isConfigured => _cloudName.isNotEmpty && _uploadPreset.isNotEmpty;

  Future<CloudinaryImage> uploadImage(
    XFile file, {
    required String folderId,
    required String userId,
  }) async {
    if (!isConfigured) {
      throw StateError(
        'Cloudinary is not configured. Run with --dart-define=CLOUDINARY_CLOUD_NAME=... and --dart-define=CLOUDINARY_UPLOAD_PRESET=...',
      );
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = 'folder_$folderId'
      ..fields['public_id_prefix'] = userId;

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        await file.readAsBytes(),
        filename: file.name,
      ),
    );

    final response = await request.send();
    final responseBody = await response.stream.bytesToString();
    final json = jsonDecode(responseBody) as Map<String, dynamic>;

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = json['error'] is Map<String, dynamic>
          ? (json['error']['message'] as String? ?? response.reasonPhrase)
          : response.reasonPhrase;
      throw StateError('Cloudinary upload failed: $message');
    }

    return CloudinaryImage.fromJson(json, _cloudName);
  }
}

class CloudinaryImage {
  const CloudinaryImage({
    required this.url,
    required this.publicId,
    required this.format,
    required this.downloadUrl,
  });

  factory CloudinaryImage.fromJson(
    Map<String, dynamic> json,
    String cloudName,
  ) {
    final publicId = json['public_id'] as String? ?? '';
    final format = json['format'] as String? ?? 'jpg';
    return CloudinaryImage(
      url: json['secure_url'] as String? ?? '',
      publicId: publicId,
      format: format,
      downloadUrl:
          'https://res.cloudinary.com/$cloudName/image/upload/fl_attachment/$publicId.$format',
    );
  }

  final String url;
  final String publicId;
  final String format;
  final String downloadUrl;

  Map<String, dynamic> toMap() {
    return {
      'url': url,
      'publicId': publicId,
      'format': format,
      'downloadUrl': downloadUrl,
    };
  }
}
