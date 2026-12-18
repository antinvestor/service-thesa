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

import 'package:flutter_test/flutter_test.dart';
import 'package:thesa/features/partition/packs/partition_input_values.dart';

void main() {
  test('blank values are left out so stored values are never cleared', () {
    final input = buildPartitionInput({
      'smtp_host': '  ',
      'smtp_password': '',
      'locale': '   ',
    });
    expect(input.values, isEmpty);
  });

  test('settings are nested and properties keep their dotted key', () {
    final input = buildPartitionInput({
      'smtp_host': 'smtp.example.com',
      'smtp_password': 'hunter2',
      'support_contacts.email': 'help@example.com',
      'locale': 'en',
    });
    expect(input.values['settings'], {
      'smtp_host': 'smtp.example.com',
      'smtp_password': 'hunter2',
    });
    expect(input.values['support_contacts.email'], 'help@example.com');
    expect(input.values['locale'], 'en');
  });

  test('values are trimmed', () {
    final input = buildPartitionInput({'branding_name': '  Stawi  '});
    expect(input.values['branding_name'], 'Stawi');
  });

  test('only the given fields are read', () {
    final input = buildPartitionInput(
      {'smtp_host': 'a', 'locale': 'en'},
      fields: const [
        PartitionInputField(
          key: 'locale',
          label: 'Language',
          target: PartitionInputTarget.property,
        ),
      ],
    );
    expect(input.values, {'locale': 'en'});
  });
}
