import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

void downloadBytes(List<int> bytes, String fileName, String mimeType) {
  final blob = html.Blob(<Object>[Uint8List.fromList(bytes)], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = fileName
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Timer(const Duration(seconds: 1), () => html.Url.revokeObjectUrl(url));
}
