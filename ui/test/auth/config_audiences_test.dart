import 'package:flutter_test/flutter_test.dart';
import 'package:thesa/core/auth/runtime_provider.dart';

void main() {
  group('buildThesaAuthConfig audiences', () {
    test('names the 12 services by the addresses sign-in accepts', () {
      expect(
        buildThesaAuthConfig().audiences,
        orderedEquals(const <String>[
          'https://api.stawi.org/tenancy',
          'https://api.stawi.org/devices',
          'https://api.stawi.org/profile',
          'https://api.stawi.org/notification',
          'https://api.stawi.org/payment',
          'https://api.stawi.org/ledger',
          'https://api.stawi.org/settings',
          'https://api.stawi.org/files',
          'https://api.stawi.org/trustage',
          'https://api.stawi.org/thesa',
          'https://api.stawi.org/audit',
          'https://api.stawi.org/geolocation',
        ]),
      );
    });
  });
}
