import 'file_export_helper.dart';

Future<FileExportResult> saveTextFile({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  return const FileExportResult(savedToFile: false);
}
