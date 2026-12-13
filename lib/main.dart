import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_router.dart';
import 'core/network/api_client.dart';
import 'design/app_design.dart';
import 'features/account/presentation/app_intro.dart';

void main() => runApp(const ProviderScope(child: DamascusFoodApp()));

class DamascusFoodApp extends ConsumerWidget {
  const DamascusFoodApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: adminOnly ? 'لوحة إدارة من البيت' : 'من البيت',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'SY'),
      supportedLocales: const [Locale('ar', 'SY')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppDesign.brand,
          surface: AppDesign.canvas,
        ),
        scaffoldBackgroundColor: AppDesign.canvas,
        fontFamily: AppDesign.fontFamily,
        useMaterial3: true,
      ),
      routerConfig: router,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: adminOnly
            ? child!
            : AppIntroOnLaunch(
                navigatorKey: router.routerDelegate.navigatorKey,
                child: child!,
              ),
      ),
    );
  }
}
