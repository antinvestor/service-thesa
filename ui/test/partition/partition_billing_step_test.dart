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
import 'package:thesa/features/partition/packs/partition_billing_step.dart';

const _context = PartitionConfigContext(
  tenantId: 'tenant',
  partitionId: 'partition',
);

class _FakeBillingStore implements BillingStore {
  _FakeBillingStore(this.snapshot);

  BillingSnapshot snapshot;
  Map<String, String>? written;

  @override
  Future<BillingSnapshot> read(PartitionConfigContext context) async =>
      snapshot;

  @override
  Future<void> writePolicy(
    PartitionConfigContext context,
    Map<String, String> values,
  ) async {
    written = values;
    snapshot = BillingSnapshot(
      catalogVersion: snapshot.catalogVersion,
      published: snapshot.published,
      plans: snapshot.plans,
      policies: {...snapshot.policies, ...values},
    );
  }
}

void main() {
  test('check reports the catalogue and each policy', () async {
    final step = PartitionBillingStep(
      store: _FakeBillingStore(const BillingSnapshot()),
    );
    final check = await step.check(_context);
    final byResource = {for (final f in check.findings) f.resource: f.status};
    expect(byResource['catalog'], PartitionConfigStatus.blocked);
    expect(
      byResource['policy:document_base_url'],
      PartitionConfigStatus.missing,
    );
    expect(check.ok, isFalse);
  });

  test('plan applies the entered policy and the fallbacks', () async {
    final step = PartitionBillingStep(
      store: _FakeBillingStore(
        const BillingSnapshot(
          published: true,
          plans: [BillingPlanInfo(name: 'Starter', currency: 'USD')],
        ),
      ),
    );
    final plan = await step.plan(
      _context,
      const PartitionConfigInput(
        values: {
          'settings': {'document_base_url': 'https://docs.example.com'},
        },
      ),
    );
    final actions = {for (final i in plan.items) i.resource: i.action};
    expect(actions['policy:document_base_url'], 'create');
    expect(actions['policy:layaway_days'], 'create');
    expect(actions['policy:renewal_policy'], 'create');
  });

  test('apply writes only the policies that change', () async {
    final store = _FakeBillingStore(
      const BillingSnapshot(
        published: true,
        plans: [BillingPlanInfo(name: 'Starter', currency: 'USD')],
        policies: {'renewal_policy': 'auto', 'layaway_days': '7'},
      ),
    );
    final step = PartitionBillingStep(store: store);
    final plan = await step.plan(
      _context,
      const PartitionConfigInput(
        values: {
          'settings': {'document_base_url': 'https://docs.example.com'},
        },
      ),
    );
    final result = await step.apply(_context, plan);
    expect(result.ok, isTrue);
    expect(store.written, {'document_base_url': 'https://docs.example.com'});
  });

  test('verify requires a published plan and every policy', () async {
    final ready = _FakeBillingStore(
      const BillingSnapshot(
        catalogVersion: 'v1',
        published: true,
        plans: [BillingPlanInfo(name: 'Starter', currency: 'USD')],
        policies: {
          'document_base_url': 'https://docs.example.com',
          'layaway_days': '7',
          'renewal_policy': 'auto',
        },
      ),
    );
    expect(
      (await PartitionBillingStep(store: ready).verify(_context)).passed,
      isTrue,
    );
    final noPlan = _FakeBillingStore(
      const BillingSnapshot(
        policies: {
          'document_base_url': 'https://docs.example.com',
          'layaway_days': '7',
          'renewal_policy': 'auto',
        },
      ),
    );
    expect(
      (await PartitionBillingStep(store: noPlan).verify(_context)).passed,
      isFalse,
    );
  });
}
