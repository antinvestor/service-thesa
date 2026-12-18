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

/// One billing setting the partition needs.
class BillingPolicyRequirement {
  const BillingPolicyRequirement({
    required this.key,
    required this.label,
    this.fallback = '',
  });

  final String key;
  final String label;
  final String fallback;
}

/// The policies the billing pack owns. The catalogue itself is platform-level
/// and only checked here.
const billingPolicyRequirements = [
  BillingPolicyRequirement(
    key: 'document_base_url',
    label: 'Document base URL',
  ),
  BillingPolicyRequirement(
    key: 'layaway_days',
    label: 'Layaway days',
    fallback: '7',
  ),
  BillingPolicyRequirement(
    key: 'renewal_policy',
    label: 'Renewal policy',
    fallback: 'auto',
  ),
];

/// One plan in the published catalogue.
class BillingPlanInfo {
  const BillingPlanInfo({required this.name, required this.currency});

  final String name;
  final String currency;
}

/// The billing state of a partition: the catalogue it can sell from and its
/// policy settings.
class BillingSnapshot {
  const BillingSnapshot({
    this.catalogVersion = '',
    this.published = false,
    this.plans = const [],
    this.policies = const {},
  });

  final String catalogVersion;
  final bool published;
  final List<BillingPlanInfo> plans;
  final Map<String, String> policies;

  bool get catalogReady => published && plans.isNotEmpty;
}

/// Reads the billing catalogue and writes the partition's billing policies.
abstract class BillingStore {
  Future<BillingSnapshot> read(PartitionConfigContext context);

  Future<void> writePolicy(
    PartitionConfigContext context,
    Map<String, String> values,
  );
}

/// Configures billing for an existing partition: checks that a published
/// catalogue offers a plan, and sets the document and renewal policies.
/// The catalogue is platform-level, so the pack never creates it.
class PartitionBillingStep extends PartitionConfigStep {
  PartitionBillingStep({
    required this.store,
    this.requirements = billingPolicyRequirements,
  });

  final BillingStore store;
  final List<BillingPolicyRequirement> requirements;

  PartitionConfigInput _lastInput = const PartitionConfigInput();

  @override
  String get id => 'billing.catalog';

  @override
  String get title => 'Billing, documents and renewal';

  @override
  String get description =>
      'A published plan to sell from, plus the document and renewal policies.';

  @override
  Set<String> get permissions => const {'setting_manage'};

  @override
  List<String> get auditEvents => const ['setting.changed'];

  String? _provided(PartitionConfigInput input, String key) {
    final direct = input.values[key];
    if (direct is String && direct.trim().isNotEmpty) return direct.trim();
    final settings = input.values['settings'];
    if (settings is Map) {
      final value = settings[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  String _desired(
    BillingPolicyRequirement requirement,
    BillingSnapshot snapshot,
    PartitionConfigInput input,
  ) {
    final provided = _provided(input, requirement.key);
    if (provided != null) return provided;
    final existing = (snapshot.policies[requirement.key] ?? '').trim();
    if (existing.isNotEmpty) return existing;
    return requirement.fallback;
  }

  @override
  Future<PartitionConfigCheck> check(PartitionConfigContext context) async {
    try {
      final snapshot = await store.read(context);
      return PartitionConfigCheck(
        findings: [
          PartitionConfigFinding(
            resource: 'catalog',
            status: snapshot.catalogReady
                ? PartitionConfigStatus.ok
                : PartitionConfigStatus.blocked,
            detail: snapshot.catalogReady
                ? '${snapshot.plans.length} plan(s) in ${snapshot.catalogVersion}'
                : 'no published plan in the billing catalogue',
          ),
          for (final requirement in requirements)
            PartitionConfigFinding(
              resource: 'policy:${requirement.key}',
              status:
                  (snapshot.policies[requirement.key] ?? '').trim().isNotEmpty
                  ? PartitionConfigStatus.ok
                  : PartitionConfigStatus.missing,
              detail: requirement.label,
            ),
        ],
      );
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
    final snapshot = await store.read(context);
    return PartitionConfigPlan(
      items: [
        if (!snapshot.catalogReady)
          const PartitionConfigPlanItem(
            action: 'blocked',
            resource: 'catalog',
            detail: 'publish a billing catalogue plan first',
          ),
        for (final requirement in requirements)
          _item(requirement, snapshot, input),
      ],
    );
  }

  PartitionConfigPlanItem _item(
    BillingPolicyRequirement requirement,
    BillingSnapshot snapshot,
    PartitionConfigInput input,
  ) {
    final have = (snapshot.policies[requirement.key] ?? '').trim();
    final want = _desired(requirement, snapshot, input);
    if (want.isEmpty) {
      return PartitionConfigPlanItem(
        action: 'needs-input',
        resource: 'policy:${requirement.key}',
        detail: requirement.label,
      );
    }
    if (have == want) {
      return PartitionConfigPlanItem(
        action: 'noop',
        resource: 'policy:${requirement.key}',
      );
    }
    return PartitionConfigPlanItem(
      action: have.isEmpty ? 'create' : 'update',
      resource: 'policy:${requirement.key}',
      detail: have.isEmpty ? want : '$have -> $want',
    );
  }

  @override
  Future<PartitionConfigResult> apply(
    PartitionConfigContext context,
    PartitionConfigPlan plan,
  ) async {
    final snapshot = await store.read(context);
    final changes = <String, String>{
      for (final requirement in requirements)
        if (_desired(requirement, snapshot, _lastInput).isNotEmpty &&
            _desired(requirement, snapshot, _lastInput) !=
                (snapshot.policies[requirement.key] ?? '').trim())
          requirement.key: _desired(requirement, snapshot, _lastInput),
    };
    if (changes.isEmpty) return const PartitionConfigResult();
    try {
      await store.writePolicy(context, changes);
      return PartitionConfigResult(
        applied: [for (final key in changes.keys) 'policy:$key'],
      );
    } catch (e) {
      return PartitionConfigResult(
        failed: [
          PartitionConfigFailure(resource: 'billing', message: e.toString()),
        ],
      );
    }
  }

  @override
  Future<PartitionConfigVerification> verify(
    PartitionConfigContext context,
  ) async {
    try {
      final snapshot = await store.read(context);
      final checks = [
        PartitionConfigFinding(
          resource: 'catalog',
          status: snapshot.catalogReady
              ? PartitionConfigStatus.ok
              : PartitionConfigStatus.needsAttention,
        ),
        for (final requirement in requirements)
          PartitionConfigFinding(
            resource: 'policy:${requirement.key}',
            status: (snapshot.policies[requirement.key] ?? '').trim().isNotEmpty
                ? PartitionConfigStatus.ok
                : PartitionConfigStatus.needsAttention,
          ),
      ];
      return PartitionConfigVerification(
        passed: checks.every((c) => c.status == PartitionConfigStatus.ok),
        checks: checks,
      );
    } catch (e) {
      return PartitionConfigVerification(
        passed: false,
        checks: [
          PartitionConfigFinding(
            resource: 'billing',
            status: PartitionConfigStatus.needsAttention,
            detail: e.toString(),
          ),
        ],
      );
    }
  }
}
