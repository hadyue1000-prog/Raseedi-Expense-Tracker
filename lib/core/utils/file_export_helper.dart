import 'file_export_stub.dart'
    if (dart.library.io) 'file_export_io.dart'
    if (dart.library.js_interop) 'file_export_web.dart' as impl;

/// نتيجة محاولة تصدير ملف محلياً أو تنزيله على المتصفح.
class FileExportResult {
  final bool savedToFile;
  final String? location;

  const FileExportResult({
    required this.savedToFile,
    this.location,
  });
}

/// أداة متعددة المنصات لحفظ ملفات CSV / JSON مباشرة على Windows / Android / Web.
class FileExportHelper {
  FileExportHelper._();

  static Future<FileExportResult> saveTextFile({
    required String filename,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) {
    return impl.saveTextFile(
      filename: filename,
      content: content,
      mimeType: mimeType,
    );
  }
}
