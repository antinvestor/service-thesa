// Copyright 2023-2026 Ant Investor Ltd
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'package:antinvestor_api_settings/antinvestor_api_settings.dart';
import 'package:antinvestor_auth_runtime/antinvestor_auth_runtime.dart';
import 'package:antinvestor_ui_core/antinvestor_ui_core.dart'
    show friendlyError;
import 'package:flutter_test/flutter_test.dart';
import 'package:thesa/core/networking/runtime_transport.dart';

import '../support/mock_auth_runtime.dart';

/// The error a save ends in when the service answers 401 with [message].
Future<Object> _saveError(String message) async {
  final runtime = MockAuthRuntime.authenticated(
    fetchHandler: (path, {method = 'GET', headers, body, timeout}) async =>
        throw AuthError(
          AuthErrorCode.apiUnauthorized,
          'API 401: {"code":"unauthenticated","message":"$message"}',
        ),
  );
  final client = SettingsServiceClient(
    RuntimeTransport(
      runtime: runtime,
      baseUrl: Uri.parse('https://settings.invalid'),
    ),
  );
  try {
    await client.set(SetRequest(value: 'v'));
  } catch (e) {
    return e;
  }
  return 'no error';
}

void main() {
  test('a sign-in too old for the change says how to continue', () async {
    final error = await _saveError('fresh login required (max_age=300)');

    expect(friendlyError(error), freshLoginMessage);
    expect(error.toString(), contains(freshLoginMessage));
  });

  test('any other refused token is left alone', () async {
    final error = await _saveError('invalid token');

    expect(error.toString(), isNot(contains(freshLoginMessage)));
    expect(error.toString(), contains('invalid token'));
  });
}
