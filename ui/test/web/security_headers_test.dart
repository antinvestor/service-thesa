import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the headers the `thesa` Cloudflare Worker serves for the console.
/// Flutter copies `web/_headers` into `build/web`, and Workers static assets
/// apply it. A regression here silently removes browser protections.
void main() {
  late String content;

  setUpAll(() {
    content = File('web/_headers').readAsStringSync();
  });

  test('declares the baseline security headers', () {
    for (final header in [
      'X-Frame-Options: DENY',
      'X-Content-Type-Options: nosniff',
      'Strict-Transport-Security: max-age=63072000; includeSubDomains; preload',
      'Referrer-Policy: strict-origin-when-cross-origin',
      "frame-ancestors 'none'",
      "object-src 'none'",
      "base-uri 'self'",
    ]) {
      expect(content, contains(header), reason: header);
    }
  });

  test('keeps the Content-Security-Policy to the origins the app uses', () {
    expect(content, contains('Content-Security-Policy:'));
    expect(content, contains('https://api.stawi.org'));
    expect(content, contains('https://oauth2.stawi.org'));
    expect(content, contains('https://fonts.gstatic.com'));
  });

  test('does not allow the retired Firebase or Analytics origins', () {
    for (final origin in [
      'firebaseio.com',
      'firebaseapp.com',
      'google-analytics.com',
      'googletagmanager.com',
    ]) {
      expect(content, isNot(contains(origin)), reason: origin);
    }
  });

  test('keeps entry points revalidating so deploys are picked up', () {
    expect(content, contains('/*.js\n  Cache-Control: no-cache'));
    expect(content, contains('/*.json\n  Cache-Control: no-cache'));
  });
}
