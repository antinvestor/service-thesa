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

/// One partition property the profile defaults pack requires.
class PartitionDefaultRequirement {
  const PartitionDefaultRequirement({
    required this.key,
    required this.label,
    this.fallback = '',
  });

  /// Dotted path in the partition properties (`support_contacts.email`).
  final String key;
  final String label;

  /// Suggested value when neither the operator nor the partition has one.
  final String fallback;
}

/// The defaults a new product partition should carry: where support mail
/// goes, the language, and the brand shown on sign-in.
const partitionDefaultRequirements = [
  PartitionDefaultRequirement(
    key: 'support_contacts.email',
    label: 'Support email',
  ),
  PartitionDefaultRequirement(
    key: 'locale',
    label: 'Default language',
    fallback: 'en',
  ),
  PartitionDefaultRequirement(key: 'branding_name', label: 'Brand name'),
  PartitionDefaultRequirement(
    key: 'branding_primary_colour',
    label: 'Brand primary colour',
    fallback: '#219c3f',
  ),
  PartitionDefaultRequirement(
    key: 'branding_website_url',
    label: 'Brand website URL',
  ),
  PartitionDefaultRequirement(key: 'support_url', label: 'Support URL'),
  PartitionDefaultRequirement(
    key: 'privacy_policy_url',
    label: 'Privacy policy URL',
  ),
  PartitionDefaultRequirement(
    key: 'terms_of_service_url',
    label: 'Terms of service URL',
  ),
];

/// The partition properties as read: flat dotted values plus the optimistic
/// locking version the update must carry.
class PartitionProperties {
  const PartitionProperties({this.values = const {}, this.version = 0});

  final Map<String, String> values;
  final int version;
}

/// Reads and writes one partition's properties.
abstract class PartitionDefaultsStore {
  Future<PartitionProperties> read(PartitionConfigContext context);

  /// Writes only [changes], merged into the current properties. The version
  /// makes a concurrent edit fail instead of being overwritten.
  Future<void> write(
    PartitionConfigContext context,
    Map<String, String> changes,
    int version,
  );
}

/// Configures the profile and branding defaults on an existing partition:
/// support contact, language and brand name. Missing values are proposed from
/// the operator's input; nothing is cleared and a blank keeps the stored one.
class PartitionDefaultsStep extends PartitionConfigStep {
  PartitionDefaultsStep({
    required this.store,
    this.requirements = partitionDefaultRequirements,
  });

  final PartitionDefaultsStore store;
  final List<PartitionDefaultRequirement> requirements;

  /// Apply never carries the operator's input, so it reuses the values of the
  /// plan call that preceded it.
  PartitionConfigInput _lastInput = const PartitionConfigInput();

  @override
  String get id => 'profile.defaults';

  @override
  String get title => 'Profile and branding defaults';

  @override
  String get description =>
      'Support contact, language and brand name stored on the partition.';

  @override
  Set<String> get permissions => const {'partition_manage'};

  @override
  List<String> get auditEvents => const ['partition.updated'];

  String _desiredValue(
    PartitionDefaultRequirement requirement,
    PartitionProperties current,
    PartitionConfigInput input,
  ) {
    final provided = input.values[requirement.key];
    if (provided is String && provided.trim().isNotEmpty) {
      return provided.trim();
    }
    final existing = (current.values[requirement.key] ?? '').trim();
    if (existing.isNotEmpty) return existing;
    return requirement.fallback;
  }

  Map<String, String> _desired(
    PartitionProperties current,
    PartitionConfigInput input,
  ) => {
    for (final requirement in requirements)
      requirement.key: _desiredValue(requirement, current, input),
  };

  List<PartitionConfigFinding> _findings(PartitionProperties current) => [
    for (final requirement in requirements)
      PartitionConfigFinding(
        resource: 'property:${requirement.key}',
        status: (current.values[requirement.key] ?? '').trim().isNotEmpty
            ? PartitionConfigStatus.ok
            : PartitionConfigStatus.missing,
        detail: (current.values[requirement.key] ?? '').trim().isNotEmpty
            ? ''
            : requirement.label,
      ),
  ];

  @override
  Future<PartitionConfigCheck> check(PartitionConfigContext context) async {
    try {
      final current = await store.read(context);
      return PartitionConfigCheck(findings: _findings(current));
    } catch (e) {
      return PartitionConfigCheck(error: e.toString());
    }
  }

  @override
  Future<PartitionConfigPlan> plan(
    PartitionConfigContext context,
    PartitionConfigInput input,
  ) async {
    _lastInput = input;
    final current = await store.read(context);
    final desired = _desired(current, input);
    final items = <PartitionConfigPlanItem>[];
    for (final requirement in requirements) {
      final have = (current.values[requirement.key] ?? '').trim();
      final want = desired[requirement.key]!;
      if (want.isEmpty) {
        items.add(
          PartitionConfigPlanItem(
            action: 'needs-input',
            resource: 'property:${requirement.key}',
            detail: requirement.label,
          ),
        );
      } else if (have == want) {
        items.add(
          PartitionConfigPlanItem(
            action: 'noop',
            resource: 'property:${requirement.key}',
          ),
        );
      } else {
        items.add(
          PartitionConfigPlanItem(
            action: have.isEmpty ? 'create' : 'update',
            resource: 'property:${requirement.key}',
            detail: have.isEmpty ? want : '$have -> $want',
          ),
        );
      }
    }
    return PartitionConfigPlan(items: items);
  }

  @override
  Future<PartitionConfigResult> apply(
    PartitionConfigContext context,
    PartitionConfigPlan plan,
  ) async {
    final current = await store.read(context);
    final desired = _desired(current, _lastInput);
    final changes = <String, String>{
      for (final requirement in requirements)
        if (desired[requirement.key]!.isNotEmpty &&
            desired[requirement.key] !=
                (current.values[requirement.key] ?? '').trim())
          requirement.key: desired[requirement.key]!,
    };
    if (changes.isEmpty) return const PartitionConfigResult();
    try {
      await store.write(context, changes, current.version);
      return PartitionConfigResult(
        applied: [for (final key in changes.keys) 'property:$key'],
      );
    } catch (e) {
      return PartitionConfigResult(
        failed: [
          PartitionConfigFailure(resource: 'partition', message: e.toString()),
        ],
      );
    }
  }

  @override
  Future<PartitionConfigVerification> verify(
    PartitionConfigContext context,
  ) async {
    try {
      final checks = _findings(await store.read(context));
      return PartitionConfigVerification(
        passed: checks.every((c) => c.status == PartitionConfigStatus.ok),
        checks: checks,
      );
    } catch (e) {
      return PartitionConfigVerification(
        passed: false,
        checks: [
          PartitionConfigFinding(
            resource: 'partition',
            status: PartitionConfigStatus.needsAttention,
            detail: e.toString(),
          ),
        ],
      );
    }
  }
}
