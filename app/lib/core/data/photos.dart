import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Photos kept as records and proof: a receipt, a bill, an after-installation photo. Taken with the
/// camera on the phone or chosen from files on a PC, turned the right way up, shrunk on the device, and
/// uploaded to a private bucket. Each one keeps when and where it was taken.
///
/// Buckets (made by the database migrations, private, read through signed links):
/// - `lead-files`: `<lead id>/<what>-<millis>.jpg`, such as the electricity bill
/// - `job-files`: `<job id>/steps/<step id>/<field key>-<millis>.jpg` for step proof, and
///   `<job id>/money/<what>-<millis>.jpg` for receipt and cheque photos

/// The camera is offered on Android; on Windows a photo is chosen from the PC's files.
bool get canTakePhoto => !kIsWeb && Platform.isAndroid;

/// One stored photo, as it is saved in a step's values or on a receipt.
class StoredPhoto {
  const StoredPhoto({required this.path, required this.at, this.lat, this.lng});

  /// The path inside its bucket.
  final String path;

  /// When it was taken (the phone's clock).
  final DateTime at;
  final double? lat;
  final double? lng;

  Map<String, dynamic> toJson() => {
        'path': path,
        'at': at.toUtc().toIso8601String(),
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      };

  /// Reads a stored value: the object above, or a plain path (older rows).
  static StoredPhoto? fromJson(Object? v) {
    if (v is String && v.isNotEmpty) return StoredPhoto(path: v, at: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true));
    if (v is! Map) return null;
    final path = v['path'];
    if (path is! String || path.isEmpty) return null;
    return StoredPhoto(
      path: path,
      at: DateTime.tryParse('${v['at']}') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      lat: (v['lat'] as num?)?.toDouble(),
      lng: (v['lng'] as num?)?.toDouble(),
    );
  }
}

/// Takes or picks a photo and returns it as a JPEG of at most [maxSide] px on its long side. Null when
/// the person cancels. Throws a FormatException when the file is not a photo.
Future<Uint8List?> pickPhoto({required bool camera, int maxSide = 1600}) async {
  final file = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: maxSide * 1.5,
    maxHeight: maxSide * 1.5,
    imageQuality: 92,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return compute(_shrink, (bytes, maxSide));
}

/// The photo the right way up as a JPEG of at most `side` px on its long side.
Uint8List shrinkPhotoTo(Uint8List bytes, int side) => _shrink((bytes, side));

Uint8List _shrink((Uint8List, int) job) {
  final (bytes, side) = job;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('not_a_photo');
  var photo = img.bakeOrientation(decoded);
  if (photo.width > side || photo.height > side) {
    photo = photo.width >= photo.height ? img.copyResize(photo, width: side) : img.copyResize(photo, height: side);
  }
  return Uint8List.fromList(img.encodeJpg(photo, quality: 80));
}

/// Uploads a JPEG to [bucket] at [path] and returns it as a stored photo with the time and place.
Future<StoredPhoto> uploadPhoto({
  required String bucket,
  required String path,
  required Uint8List jpeg,
  double? lat,
  double? lng,
}) async {
  await Supabase.instance.client.storage
      .from(bucket)
      .uploadBinary(path, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
  return StoredPhoto(path: path, at: DateTime.now(), lat: lat, lng: lng);
}

/// A unique file name for a new photo: `<what>-<millis>.jpg`.
String photoName(String what) => '$what-${DateTime.now().millisecondsSinceEpoch}.jpg';

/// Signed links (valid for a day) for showing photos; paths that fail are left out.
Future<Map<String, String>> signedPhotoUrls(String bucket, List<String> paths) async {
  if (paths.isEmpty) return const {};
  // ignore: deprecated_member_use
  final signed = await Supabase.instance.client.storage.from(bucket).createSignedUrls(paths, 60 * 60 * 24);
  return {
    for (final s in signed)
      if (s.signedUrl.isNotEmpty) s.path: s.signedUrl,
  };
}
