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

import 'package:antinvestor_ui_core/antinvestor_ui_core.dart';

/// Where an operator-entered value is written.
enum PartitionInputTarget {
  /// A service-settings entry, collected under `settings`.
  setting,

  /// A partition property, keyed by its dotted path.
  property,
}

/// One editable value of the composed packs.
class PartitionInputField {
  const PartitionInputField({
    required this.key,
    required this.label,
    this.target = PartitionInputTarget.setting,
    this.secret = false,
    this.hint = '',
    this.group = '',
  });

  /// Setting key or dotted property path.
  final String key;
  final String label;
  final PartitionInputTarget target;
  final bool secret;
  final String hint;

  /// Group heading; defaults from [target].
  final String group;

  String get groupLabel => group.isNotEmpty
      ? group
      : target == PartitionInputTarget.property
      ? 'Partition properties'
      : 'Notification channel settings';
}

/// The values the Thesa host can supply to the packs it composes.
const partitionInputFields = [
  PartitionInputField(
    key: 'smtp_host',
    label: 'SMTP host',
    hint: 'smtp.example.com',
  ),
  PartitionInputField(key: 'smtp_port', label: 'SMTP port', hint: '587'),
  PartitionInputField(
    key: 'smtp_tls_mode',
    label: 'TLS mode',
    hint: 'starttls',
  ),
  PartitionInputField(key: 'smtp_from_address', label: 'Sender address'),
  PartitionInputField(key: 'smtp_from_name', label: 'Sender name'),
  PartitionInputField(key: 'smtp_username', label: 'SMTP username'),
  PartitionInputField(
    key: 'smtp_password',
    label: 'SMTP password',
    secret: true,
  ),
  PartitionInputField(
    key: 'support_contacts.email',
    label: 'Support email',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'locale',
    label: 'Default language',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'branding_name',
    label: 'Brand name',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'branding_primary_colour',
    label: 'Brand primary colour',
    hint: '#219c3f',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'branding_website_url',
    label: 'Brand website URL',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'support_url',
    label: 'Support URL',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'privacy_policy_url',
    label: 'Privacy policy URL',
    target: PartitionInputTarget.property,
  ),
  PartitionInputField(
    key: 'terms_of_service_url',
    label: 'Terms of service URL',
    target: PartitionInputTarget.property,
  ),
];

/// The wizard input for the operator's raw text.
///
/// Blank values are left out, so an empty field never clears a stored value
/// or a stored secret. Settings are nested under `settings`; properties keep
/// their dotted key.
PartitionConfigInput buildPartitionInput(
  Map<String, String> raw, {
  List<PartitionInputField> fields = partitionInputFields,
}) {
  final settings = <String, String>{};
  final values = <String, Object>{};
  for (final field in fields) {
    final value = (raw[field.key] ?? '').trim();
    if (value.isEmpty) continue;
    switch (field.target) {
      case PartitionInputTarget.setting:
        settings[field.key] = value;
      case PartitionInputTarget.property:
        values[field.key] = value;
    }
  }
  if (settings.isNotEmpty) values['settings'] = settings;
  return PartitionConfigInput(values: values);
}
