import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'file_export_helper.dart';

Future<FileExportResult> saveTextFile({
  required String filename,
  required String content,
  required String mimeType,
}) async {
  try {
    final bytes = utf8.encode(content);
    final blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename
      ..style.display = 'none';
    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);
    return FileExportResult(savedToFile: true, location: filename);
  } catch (_) {
    return const FileExportResult(savedToFile: false);
  }
}
