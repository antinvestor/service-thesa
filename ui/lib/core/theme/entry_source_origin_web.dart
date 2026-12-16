import 'package:web/web.dart' as web;

/// The origin that sent the browser to the admin, from the referrer. Empty
/// on a direct visit or when the opener suppressed it.
String entrySourceOriginImpl() {
  final uri = Uri.tryParse(web.document.referrer);
  if (uri == null || uri.host.isEmpty) return '';
  final port = uri.hasPort ? ':${uri.port}' : '';
  return '${uri.scheme}://${uri.host}$port';
}
