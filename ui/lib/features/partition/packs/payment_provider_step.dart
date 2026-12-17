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

/// One credential a payment provider needs.
class ProviderCredential {
  const ProviderCredential({
    required this.key,
    required this.label,
    this.secret = true,
    this.hint = '',
  });

  /// JSON key in the settings connection, e.g. `X-PAYSAFE_API_KEY`.
  final String key;
  final String label;
  final bool secret;
  final String hint;
}

/// A payment provider the wizard can configure.
///
/// Credentials live in the settings service as one connection per tenancy,
/// named [providerConnectionName]. The integration resolves it for the
/// tenant/partition named in its webhook URL, so the same provider can hold
/// different credentials for every partition.
class PaymentProvider {
  const PaymentProvider({
    required this.id,
    required this.label,
    required this.integrationName,
    required this.integrationId,
    required this.webhookPath,
    required this.credentials,
    this.tenantKey = '',
    this.partitionKey = '',
    this.environmentKey = '',
  });

  final String id;
  final String label;

  /// Settings `object` and `module` of the connection.
  final String integrationName;

  /// Settings `object_id` of the connection.
  final String integrationId;

  /// Path the provider's webhook server is mounted on, before the tenancy.
  final String webhookPath;
  final List<ProviderCredential> credentials;

  /// JSON keys that bind a connection to its tenancy (checked by the service).
  final String tenantKey;
  final String partitionKey;
  final String environmentKey;

  Set<String> get credentialKeys => {for (final c in credentials) c.key};
}

/// Paysafe card payments. The webhook server lives in the paysafe integration
/// (`api.stawi.org/payment-paysafe/webhook/paysafe[/<tenant>/<partition>]`).
const paysafeProvider = PaymentProvider(
  id: 'paysafe',
  label: 'Paysafe card payments',
  integrationName: 'Paysafe',
  integrationId: 'Default',
  webhookPath: '/payment-paysafe/webhook/paysafe',
  tenantKey: 'X-PAYSAFE_TENANT_ID',
  partitionKey: 'X-PAYSAFE_PARTITION_ID',
  environmentKey: 'X-PAYSAFE_ENVIRONMENT',
  credentials: [
    ProviderCredential(key: 'X-PAYSAFE_API_KEY', label: 'API key'),
    ProviderCredential(
      key: 'X-PAYSAFE_SINGLE_USE_TOKEN_KEY',
      label: 'Single-use token key',
      secret: false,
    ),
    ProviderCredential(
      key: 'X-PAYSAFE_WEBHOOK_HMAC_KEY',
      label: 'Webhook HMAC key',
    ),
    ProviderCredential(
      key: 'X-PAYSAFE_ACCOUNT_IDS',
      label: 'Account ids',
      secret: false,
      hint: '{"USD":"1001234567"}',
    ),
    ProviderCredential(
      key: 'X-PAYSAFE_ENVIRONMENT',
      label: 'Environment',
      secret: false,
      hint: 'test or live',
    ),
  ],
);

/// Settings connection holding a tenancy's provider account:
/// `tenant:<tenant_id>` or `tenant:<tenant_id>/partition:<partition_id>`.
String providerConnectionName(String tenantId, String partitionId) {
  final base = 'tenant:$tenantId';
  return partitionId.isEmpty ? base : '$base/partition:$partitionId';
}

/// Webhook URL to register in the provider's portal for a partition.
String providerWebhookUrl(
  String apiBase,
  PaymentProvider provider,
  String tenantId,
  String partitionId,
) {
  final base = apiBase.endsWith('/')
      ? apiBase.substring(0, apiBase.length - 1)
      : apiBase;
  return '$base${provider.webhookPath}/$tenantId/$partitionId';
}

/// What the settings service holds for one provider connection.
class ProviderConnection {
  const ProviderConnection({this.present = false, this.values = const {}});

  /// A settings entry exists. For a secret entry the values are unreadable by
  /// design, but the connection is configured.
  final bool present;

  /// Readable (non-secret) values.
  final Map<String, String> values;
}

/// Reads and writes provider connections in the settings service.
abstract class ProviderConnectionStore {
  Future<ProviderConnection> read(
    PartitionConfigContext context,
    PaymentProvider provider,
    String connection,
  );

  /// Writes the connection's JSON value. Secrets are write-only: an existing
  /// connection is never overwritten by the wizard.
  Future<void> write(
    PartitionConfigContext context,
    PaymentProvider provider,
    String connection,
    Map<String, String> values,
  );
}

/// Sets up a payment provider's credentials for one partition and shows the
/// webhook URL to register.
///
/// The same provider can be configured in several partitions: the connection
/// name and the credentials both carry the tenancy, and the service refuses a
/// connection bound to another one.
class PaymentProviderStep extends PartitionConfigStep {
  PaymentProviderStep({
    required this.provider,
    required this.store,
    this.apiBase = 'https://api.stawi.org',
    this.targetTenantId = '',
    this.targetPartitionId = '',
  });

  final PaymentProvider provider;
  final ProviderConnectionStore store;
  final String apiBase;

  /// The partition selected as the webhook target. Empty means the active one.
  final String targetTenantId;
  final String targetPartitionId;

  /// Apply never carries the operator's input, so it reuses the last plan.
  PartitionConfigInput _lastInput = const PartitionConfigInput();

  String tenantFor(PartitionConfigContext context) =>
      targetTenantId.isEmpty ? context.tenantId : targetTenantId;

  String partitionFor(PartitionConfigContext context) =>
      targetPartitionId.isEmpty ? context.partitionId : targetPartitionId;

  String connectionFor(PartitionConfigContext context) =>
      providerConnectionName(tenantFor(context), partitionFor(context));

  String webhookUrlFor(PartitionConfigContext context) => providerWebhookUrl(
    apiBase,
    provider,
    tenantFor(context),
    partitionFor(context),
  );

  /// Credentials can only be written in the partition that owns the session:
  /// the settings client is scoped by the JWT.
  bool isActivePartition(PartitionConfigContext context) =>
      tenantFor(context) == context.tenantId &&
      partitionFor(context) == context.partitionId;

  @override
  String get id => 'payments.${provider.id}';

  @override
  String get title => '${provider.label} credentials';

  @override
  String get description =>
      'Provider account for this partition. Each partition can hold its own credentials for the same provider.';

  @override
  Set<String> get permissions => const {'setting_manage'};

  @override
  List<String> get auditEvents => const ['setting.changed'];

  Map<String, String> _provided(PartitionConfigInput input) {
    final raw = input.values['settings'];
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        if (provider.credentialKeys.contains(entry.key.toString()) &&
            entry.value.toString().trim().isNotEmpty)
          entry.key.toString(): entry.value.toString().trim(),
    };
  }

  Map<String, String> _valuesFor(
    PartitionConfigContext context,
    Map<String, String> provided,
  ) => {
    ...provided,
    if (provider.tenantKey.isNotEmpty) provider.tenantKey: tenantFor(context),
    if (provider.partitionKey.isNotEmpty)
      provider.partitionKey: partitionFor(context),
  };

  @override
  Future<PartitionConfigCheck> check(PartitionConfigContext context) async {
    final connection = connectionFor(context);
    final findings = <PartitionConfigFinding>[
      PartitionConfigFinding(
        resource: 'webhook',
        status: PartitionConfigStatus.ok,
        detail: webhookUrlFor(context),
      ),
    ];
    if (!isActivePartition(context)) {
      findings.add(
        PartitionConfigFinding(
          resource: 'connection:$connection',
          status: PartitionConfigStatus.blocked,
          detail:
              'Open partition ${partitionFor(context)} to configure its credentials',
        ),
      );
      return PartitionConfigCheck(findings: findings);
    }
    try {
      final current = await store.read(context, provider, connection);
      findings.add(
        PartitionConfigFinding(
          resource: 'connection:$connection',
          status: current.present
              ? PartitionConfigStatus.ok
              : PartitionConfigStatus.missing,
          detail: current.present ? '' : provider.integrationName,
        ),
      );
    } catch (e) {
      return PartitionConfigCheck(error: e.toString());
    }
    return PartitionConfigCheck(findings: findings);
  }

  @override
  Future<PartitionConfigPlan> plan(
    PartitionConfigContext context,
    PartitionConfigInput input,
  ) async {
    _lastInput = input;
    final connection = connectionFor(context);
    if (!isActivePartition(context)) {
      return PartitionConfigPlan(
        items: [
          PartitionConfigPlanItem(
            action: 'blocked',
            resource: 'connection:$connection',
            detail: 'Open partition ${partitionFor(context)} first',
          ),
        ],
      );
    }
    final current = await store.read(context, provider, connection);
    if (current.present) {
      return PartitionConfigPlan(
        items: [
          PartitionConfigPlanItem(
            action: 'noop',
            resource: 'connection:$connection',
            detail: 'credentials already set (secrets are never overwritten)',
          ),
        ],
      );
    }
    final provided = _provided(input);
    return PartitionConfigPlan(
      items: [
        for (final credential in provider.credentials)
          PartitionConfigPlanItem(
            action: provided.containsKey(credential.key)
                ? 'create'
                : 'needs-input',
            resource: 'credential:${credential.key}',
            detail: credential.label,
          ),
      ],
    );
  }

  @override
  Future<PartitionConfigResult> apply(
    PartitionConfigContext context,
    PartitionConfigPlan plan,
  ) async {
    final connection = connectionFor(context);
    if (!isActivePartition(context)) {
      return PartitionConfigResult(
        failed: [
          PartitionConfigFailure(
            resource: 'connection:$connection',
            message: 'Open partition ${partitionFor(context)} first',
          ),
        ],
      );
    }
    final current = await store.read(context, provider, connection);
    if (current.present) return const PartitionConfigResult();
    final values = _valuesFor(context, _provided(_lastInput));
    try {
      await store.write(context, provider, connection, values);
      return PartitionConfigResult(
        applied: [for (final key in values.keys) 'credential:$key'],
      );
    } catch (e) {
      return PartitionConfigResult(
        failed: [
          PartitionConfigFailure(
            resource: 'connection:$connection',
            message: e.toString(),
          ),
        ],
      );
    }
  }

  @override
  Future<PartitionConfigVerification> verify(
    PartitionConfigContext context,
  ) async {
    final connection = connectionFor(context);
    try {
      final current = await store.read(context, provider, connection);
      return PartitionConfigVerification(
        passed: current.present,
        checks: [
          PartitionConfigFinding(
            resource: 'connection:$connection',
            status: current.present
                ? PartitionConfigStatus.ok
                : PartitionConfigStatus.needsAttention,
          ),
        ],
      );
    } catch (e) {
      return PartitionConfigVerification(
        passed: false,
        checks: [
          PartitionConfigFinding(
            resource: 'connection:$connection',
            status: PartitionConfigStatus.needsAttention,
            detail: e.toString(),
          ),
        ],
      );
    }
  }
}
