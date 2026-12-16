import 'entry_source_origin_stub.dart'
    if (dart.library.js_interop) 'entry_source_origin_web.dart';

/// The origin that opened the admin (the browser referrer), or ''.
String entrySourceOrigin() => entrySourceOriginImpl();
