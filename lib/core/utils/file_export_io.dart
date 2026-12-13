import 'dart:io';
import 'file_export_helper.dart';

Future<FileExportResult> saveTextFile({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  try {
    Directory? targetDir;

    if (Platform.isWindows) {
      final home = Platform.environment['USERPROFILE'];
      if (home != null && home.isNotEmpty) {
        final downloads = Directory('$home\\Downloads');
        if (await downloads.exists()) {
          targetDir = downloads;
        }
      }
    } else if (Platform.isMacOS || Platform.isLinux) {
      final home = Platform.environment['HOME'];
      if (home != null && home.isNotEmpty) {
        final downloads = Directory('$home/Downloads');
        if (await downloads.exists()) {
          targetDir = downloads;
        }
      }
    } else if (Platform.isAndroid) {
      final downloads = Directory('/storage/emulated/0/Download');
      if (await downloads.exists()) {
        targetDir = downloads;
      }
    }

    targetDir ??= Directory.systemTemp;
    final sep = Platform.pathSeparator;
    final file = File('${targetDir.path}$sep$filename');
    await file.writeAsString(content, flush: true);
    return FileExportResult(savedToFile: true, location: file.path);
  } catch (_) {
    // محاولة أخيرة عبر المجلد المؤقت إذا كانت صلاحية التخزين الخارجي مقيدة
    try {
      final sep = Platform.pathSeparator;
      final file = File('${Directory.systemTemp.path}$sep$filename');
      await file.writeAsString(content, flush: true);
      return FileExportResult(savedToFile: true, location: file.path);
    } catch (_) {
      return const FileExportResult(savedToFile: false);
    }
  }
}
