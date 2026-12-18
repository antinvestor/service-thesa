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
import 'package:thesa/features/partition/packs/payment_provider_step.dart';

const _context = PartitionConfigContext(
  tenantId: 'tenant1',
  partitionId: 'part1',
);

class _FakeStore implements ProviderConnectionStore {
  _FakeStore({this.connection = const ProviderConnection()});

  ProviderConnection connection;
  Map<String, String>? written;

  @override
  Future<ProviderConnection> read(
    PartitionConfigContext context,
    PaymentProvider provider,
    String connection,
  ) async => this.connection;

  @override
  Future<void> write(
    PartitionConfigContext context,
    PaymentProvider provider,
    String connection,
    Map<String, String> values,
  ) async {
    written = values;
    this.connection = const ProviderConnection(present: true);
  }
}

const _input = PartitionConfigInput(
  values: {
    'settings': {'X-PAYSAFE_API_KEY': 'key-1', 'X-PAYSAFE_ENVIRONMENT': 'test'},
  },
);

void main() {
  test('a provider connection and webhook URL are tenancy-scoped', () {
    expect(providerConnectionName('t', 'p'), 'tenant:t/partition:p');
    expect(providerConnectionName('t', ''), 'tenant:t');
    expect(
      providerWebhookUrl('https://api.example.com/', paysafeProvider, 't', 'p'),
      'https://api.example.com/payment-paysafe/webhook/paysafe/t/p',
    );
  });

  test('check reports the connection as missing or ok', () async {
    final step = PaymentProviderStep(
      provider: paysafeProvider,
      store: _FakeStore(),
    );
    final missing = await step.check(_context);
    expect(
      missing.findings
          .firstWhere((f) => f.resource.startsWith('connection:'))
          .status,
      PartitionConfigStatus.missing,
    );
    final configured = PaymentProviderStep(
      provider: paysafeProvider,
      store: _FakeStore(connection: const ProviderConnection(present: true)),
    );
    expect((await configured.check(_context)).ok, isTrue);
  });

  test('plan asks for the credentials that were not entered', () async {
    final step = PaymentProviderStep(
      provider: paysafeProvider,
      store: _FakeStore(),
    );
    final plan = await step.plan(_context, _input);
    final actions = {for (final i in plan.items) i.resource: i.action};
    expect(actions['credential:X-PAYSAFE_API_KEY'], 'create');
    expect(actions['credential:X-PAYSAFE_WEBHOOK_HMAC_KEY'], 'needs-input');
  });

  test('apply writes entered values bound to the tenancy', () async {
    final store = _FakeStore();
    final step = PaymentProviderStep(provider: paysafeProvider, store: store);
    final plan = await step.plan(_context, _input);
    final result = await step.apply(_context, plan);
    expect(result.ok, isTrue);
    expect(store.written, {
      'X-PAYSAFE_API_KEY': 'key-1',
      'X-PAYSAFE_ENVIRONMENT': 'test',
      'X-PAYSAFE_TENANT_ID': 'tenant1',
      'X-PAYSAFE_PARTITION_ID': 'part1',
    });
  });

  test('apply never overwrites an existing connection', () async {
    final store = _FakeStore(
      connection: const ProviderConnection(present: true),
    );
    final step = PaymentProviderStep(provider: paysafeProvider, store: store);
    final plan = await step.plan(_context, _input);
    await step.apply(_context, plan);
    expect(store.written, isNull);
  });

  test('another partition is blocked until it is the active one', () async {
    final step = PaymentProviderStep(
      provider: paysafeProvider,
      store: _FakeStore(),
      targetPartitionId: 'part2',
    );
    final check = await step.check(_context);
    expect(
      check.findings
          .firstWhere((f) => f.resource.startsWith('connection:'))
          .status,
      PartitionConfigStatus.blocked,
    );
    final plan = await step.plan(_context, _input);
    expect(plan.items.single.action, 'blocked');
  });

  test('verify passes once the connection is configured', () async {
    final step = PaymentProviderStep(
      provider: paysafeProvider,
      store: _FakeStore(connection: const ProviderConnection(present: true)),
    );
    expect((await step.verify(_context)).passed, isTrue);
  });
}
