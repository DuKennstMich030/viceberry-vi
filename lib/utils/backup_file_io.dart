import 'dart:io';

Future<void> writeBackupBytes(String path, List<int> bytes) async {
  await File(path).writeAsBytes(bytes, flush: true);
}

Future<bool> backupFileExists(String path) => File(path).exists();

Future<void> deleteBackupFileIfExists(String path) async {
  final file = File(path);
  if (await file.exists()) await file.delete();
}
