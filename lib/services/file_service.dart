import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';

class FileService {
  /// Opens the device's native file explorer to pick any file.
  static Future<PlatformFile?> pickFile() async {
    try {
      // Direct static call (Compatible with file_picker 11.x)
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        type: FileType.any,
      );

      if (result != null) {
        return result.files.first;
      }
      return null;
    } catch (e) {
      debugPrint("Error picking file: $e");
      return null;
    }
  }

  /// Converts bytes to a readable format (e.g., 2.5 MB)
  static String formatBytes(int bytes) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB", "TB"];
    var i = 0;
    double size = bytes.toDouble();
    while (size > 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(2)} ${suffixes[i]}';
  }
}
