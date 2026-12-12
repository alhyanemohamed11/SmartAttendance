import 'dart:io';

Future<void> cleanupCapture(String path) async {
  try {
    await File(path).delete();
  } catch (_) {}
}
