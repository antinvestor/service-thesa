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

/// One prerequisite of a payment acceptance run.
class AcceptanceCheckResult {
  const AcceptanceCheckResult({
    required this.resource,
    required this.ok,
    this.detail = '',
  });

  final String resource;
  final bool ok;
  final String detail;
}

/// Checks whether a partition is ready to accept a payment end to end.
///
/// It is read-only on purpose: a real sandbox charge moves money and creates
/// invoices, so the operator runs it, not a configuration check.
abstract class AcceptanceProbe {
  Future<List<AcceptanceCheckResult>> prerequisites(
    PartitionConfigContext context,
  );
}

/// The acceptance step: proves the chain a payment needs
/// (method -> ledger -> billing plan -> contact) is configured.
class PartitionAcceptanceStep extends PartitionConfigStep {
  PartitionAcceptanceStep({required this.probe});

  final AcceptanceProbe probe;

  @override
  String get id => 'acceptance';

  @override
  String get title => 'Payment acceptance';

  @override
  String get description =>
      'Prerequisites for an end-to-end sandbox payment. No charge is made.';

  @override
  Set<String> get permissions => const {};

  List<PartitionConfigFinding> _findings(List<AcceptanceCheckResult> checks) =>
      [
        for (final check in checks)
          PartitionConfigFinding(
            resource: check.resource,
            status: check.ok
                ? PartitionConfigStatus.ok
                : PartitionConfigStatus.needsAttention,
            detail: check.detail,
          ),
      ];

  @override
  Future<PartitionConfigCheck> check(PartitionConfigContext context) async {
    try {
      return PartitionConfigCheck(
        findings: _findings(await probe.prerequisites(context)),
      );
    } catch (e) {
      return PartitionConfigCheck(error: e.toString());
    }
  }

  @override
  Future<PartitionConfigPlan> plan(
    PartitionConfigContext context,
    PartitionConfigInput input,
  ) async => const PartitionConfigPlan(
    items: [
      PartitionConfigPlanItem(
        action: 'noop',
        resource: 'acceptance',
        detail: 'read-only: run the sandbox payment after the checks pass',
      ),
    ],
  );

  @override
  Future<PartitionConfigVerification> verify(
    PartitionConfigContext context,
  ) async {
    try {
      final checks = _findings(await probe.prerequisites(context));
      return PartitionConfigVerification(
        passed: checks.every((c) => c.status == PartitionConfigStatus.ok),
        checks: checks,
      );
    } catch (e) {
      return PartitionConfigVerification(
        passed: false,
        checks: [
          PartitionConfigFinding(
            resource: 'acceptance',
            status: PartitionConfigStatus.needsAttention,
            detail: e.toString(),
          ),
        ],
      );
    }
  }
}
