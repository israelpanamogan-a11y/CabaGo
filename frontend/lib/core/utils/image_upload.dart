/// Pick an image and upload it to `POST /uploads` (P5).
///
/// Web- and mobile-safe: `file_picker` returns in-memory bytes, and the
/// upload goes through `ApiClient.uploadBytes` (multipart). Returns the
/// absolute `file_url` the backend answers with, or null when the picker
/// was cancelled. Throws [ApiException]-style errors on upload failure so
/// the caller can surface them.
library;

import "package:file_picker/file_picker.dart";

import "../network/api_client.dart";
import "../network/api_endpoints.dart";

/// Backend limit: 5 MB (`upload_max_bytes`), extensions png/jpg/jpeg/webp/gif.
const int kMaxUploadBytes = 5 * 1024 * 1024;

/// Opens the OS image picker, validates size, uploads under [folder]
/// (`restaurants` | `menu_items` | `misc`) and returns the served URL.
Future<String?> pickAndUploadImage({required String folder}) async {
  // file_picker ≥13: static methods, non-nullable list (empty = cancel),
  // and PlatformFile content is read async (readAsBytes/length).
  final picked = await FilePicker.pickFiles(type: FileType.image);
  if (picked.isEmpty) return null; // cancelled

  final file = picked.first;
  final size = await file.length();
  if (size != null && size > kMaxUploadBytes) {
    throw Exception(
        "That image is ${(size / (1024 * 1024)).toStringAsFixed(1)} MB — the limit is 5 MB.");
  }
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) {
    throw Exception("Couldn't read that image — try a different file.");
  }
  if (size == null && bytes.length > kMaxUploadBytes) {
    throw Exception("That image is over the 5 MB limit.");
  }

  final data = await ApiClient.instance.uploadBytes(
    ApiEndpoints.uploads,
    bytes: bytes,
    fileName: file.name.isEmpty ? "image" : file.name,
    folder: folder,
  );
  final url = data is Map ? data["file_url"] as String? : null;
  if (url == null) throw Exception("Upload finished without a URL.");
  return url;
}
