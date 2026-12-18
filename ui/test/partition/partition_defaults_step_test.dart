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
import 'package:thesa/features/partition/packs/partition_defaults_step.dart';

const _context = PartitionConfigContext(
  tenantId: 'tenant',
  partitionId: 'partition',
);

class _FakeStore implements PartitionDefaultsStore {
  _FakeStore([Map<String, String>? values]) : values = values ?? {};

  Map<String, String> values;
  int version = 1;
  Map<String, String> written = {};
  bool fail = false;

  @override
  Future<PartitionProperties> read(PartitionConfigContext context) async {
    if (fail) throw StateError('tenancy unavailable');
    return PartitionProperties(values: Map.of(values), version: version);
  }

  @override
  Future<void> write(
    PartitionConfigContext context,
    Map<String, String> changes,
    int version,
  ) async {
    if (fail) throw StateError('tenancy unavailable');
    written = changes;
    values.addAll(changes);
  }
}

void main() {
  test('check reports each required property as missing or ok', () async {
    final store = _FakeStore({'locale': 'en'});
    final check = await PartitionDefaultsStep(store: store).check(_context);
    final byKey = {for (final f in check.findings) f.resource: f.status};
    expect(
      byKey['property:support_contacts.email'],
      PartitionConfigStatus.missing,
    );
    expect(byKey['property:locale'], PartitionConfigStatus.ok);
    expect(byKey['property:branding_name'], PartitionConfigStatus.missing);
    expect(check.ok, isFalse);
  });

  test('plan proposes create, update and noop', () async {
    final store = _FakeStore({'locale': 'fr'});
    final step = PartitionDefaultsStep(store: store);
    final plan = await step.plan(
      _context,
      const PartitionConfigInput(
        values: {'support_contacts.email': 'help@example.com', 'locale': 'en'},
      ),
    );
    final actions = {for (final i in plan.items) i.resource: i.action};
    expect(actions['property:support_contacts.email'], 'create');
    expect(actions['property:locale'], 'update');
    expect(actions['property:branding_name'], 'needs-input');
  });

  test('apply writes only the changed properties', () async {
    final store = _FakeStore({'locale': 'en'});
    final step = PartitionDefaultsStep(store: store);
    final plan = await step.plan(
      _context,
      const PartitionConfigInput(
        values: {
          'support_contacts.email': 'help@example.com',
          'branding_name': 'Stawi',
        },
      ),
    );
    final result = await step.apply(_context, plan);
    expect(result.ok, isTrue);
    expect(store.written['support_contacts.email'], 'help@example.com');
    expect(store.written['branding_name'], 'Stawi');
    // The operator did not touch it and it was already set.
    expect(store.written.containsKey('locale'), isFalse);
    expect(result.applied, contains('property:branding_name'));
  });

  test('verify passes once every property is present', () async {
    final store = _FakeStore({
      for (final requirement in partitionDefaultRequirements)
        requirement.key: 'value-${requirement.key}',
    });
    final verification = await PartitionDefaultsStep(
      store: store,
    ).verify(_context);
    expect(verification.passed, isTrue);
  });

  test('a service error is reported, not thrown', () async {
    final store = _FakeStore()..fail = true;
    final step = PartitionDefaultsStep(store: store);
    final check = await step.check(_context);
    expect(check.error, contains('tenancy unavailable'));
    final verification = await step.verify(_context);
    expect(verification.passed, isFalse);
  });
}
