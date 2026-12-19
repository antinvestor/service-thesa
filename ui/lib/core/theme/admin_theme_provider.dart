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
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/partition/data/partition_repository.dart';
import '../services/api_config.dart';
import 'entry_source_origin.dart';
import '../services/tenant_context.dart';

/// House brand while a partition's own branding loads (or is absent).
const thesaFallbackBrand = AdminBranding(name: 'Thesa');

/// The signed-in partition's brand, read from the same tenancy properties the
/// sign-in page and the hosted checkout use.
final thesaBrandingProvider = FutureProvider<AdminBranding>((ref) async {
  final ctx = await ref.watch(jwtTenantContextProvider.future);
  if (ctx.partitionId.isEmpty) return thesaFallbackBrand;
  try {
    final repo = await ref.watch(partitionRepositoryProvider.future);
    final partition = await repo.getPartition(ctx.partitionId);
    final properties = <String, dynamic>{
      for (final entry in partition.properties.fields.entries)
        entry.key: entry.value.stringValue,
    };
    return AdminBranding.fromProperties(properties).merge(thesaFallbackBrand);
  } catch (_) {
    // Branding is cosmetic: a failed read keeps the house brand.
    return thesaFallbackBrand;
  }
});

/// Light / dark / system preference.
final thesaThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

/// How this admin was opened (redirect, popup or embed) and where to return.
///
/// `ADMIN_RETURN_ORIGINS` (comma separated) is the allowlist; a product not on
/// it cannot be returned to, so the admin never becomes an open redirect.
final thesaEntryProvider = Provider<AdminEntryContext>((ref) {
  // The product that opened us is the referrer of the first navigation:
  // no per-site allowlist to maintain. ADMIN_RETURN_ORIGINS stays as an
  // optional extra (a return to a site the browser does not refer).
  final source = entrySourceOrigin();
  return AdminEntryContext.fromUri(
    Uri.base,
    allowedReturnOrigins: [
      if (source.isNotEmpty) source,
      ...ApiConfig.adminReturnOrigins,
    ],
    sourceLabel: 'Thesa',
  );
});
