import 'dart:html' as html;

Future<String> fetchUpdateText(String url) {
  return html.HttpRequest.getString(url);
}
