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
import 'package:flutter_test/flutter_test.dart';
import 'package:thesa/features/partition/packs/partition_acceptance_step.dart';

const _context = PartitionConfigContext(
  tenantId: 'tenant',
  partitionId: 'partition',
);

class _FakeProbe implements AcceptanceProbe {
  _FakeProbe(this.checks);

  List<AcceptanceCheckResult> checks;

  @override
  Future<List<AcceptanceCheckResult>> prerequisites(
    PartitionConfigContext context,
  ) async => checks;
}

void main() {
  test('check maps every prerequisite to a finding', () async {
    final step = PartitionAcceptanceStep(
      probe: _FakeProbe(const [
        AcceptanceCheckResult(
          resource: 'payment methods',
          ok: true,
          detail: 'card',
        ),
        AcceptanceCheckResult(
          resource: 'billing plan',
          ok: false,
          detail: 'no published plan',
        ),
      ]),
    );
    final check = await step.check(_context);
    final byResource = {for (final f in check.findings) f.resource: f.status};
    expect(byResource['payment methods'], PartitionConfigStatus.ok);
    expect(byResource['billing plan'], PartitionConfigStatus.needsAttention);
  });

  test('the plan is a no-op: acceptance is a test, not a change', () async {
    final step = PartitionAcceptanceStep(probe: _FakeProbe(const []));
    final plan = await step.plan(_context, const PartitionConfigInput());
    expect(plan.items.single.action, 'noop');
  });

  test('verify passes only when every prerequisite passes', () async {
    final ready = PartitionAcceptanceStep(
      probe: _FakeProbe(const [
        AcceptanceCheckResult(resource: 'payment methods', ok: true),
        AcceptanceCheckResult(resource: 'billing plan', ok: true),
      ]),
    );
    expect((await ready.verify(_context)).passed, isTrue);
    final notReady = PartitionAcceptanceStep(
      probe: _FakeProbe(const [
        AcceptanceCheckResult(resource: 'payment methods', ok: true),
        AcceptanceCheckResult(resource: 'billing plan', ok: false),
      ]),
    );
    expect((await notReady.verify(_context)).passed, isFalse);
  });
}
