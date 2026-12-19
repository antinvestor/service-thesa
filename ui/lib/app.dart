import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/admin_theme_provider.dart';

import 'package:antinvestor_ui_core/antinvestor_ui_core.dart';

class ThesaApp extends ConsumerWidget {
  const ThesaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final branding =
        ref.watch(thesaBrandingProvider).value ?? thesaFallbackBrand;
    final entry = ref.watch(thesaEntryProvider);

    return AdminEntryScope(
      entry: entry,
      child: MaterialApp.router(
        title: branding.name.isEmpty ? 'Thesa Admin' : branding.name,
        debugShowCheckedModeBanner: false,
        theme: AdminTheme.build(
          brightness: Brightness.light,
          branding: branding,
        ),
        darkTheme: AdminTheme.build(
          brightness: Brightness.dark,
          branding: branding,
        ),
        themeMode: ref.watch(thesaThemeModeProvider),
        routerConfig: router,
      ),
    );
  }
}
