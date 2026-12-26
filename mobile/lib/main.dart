import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/auth_screens.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/api_client.dart';
import 'services/session_storage.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/common_widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SecureSessionStorage();
  final api = ApiClient(storage: storage);
  final controller = AppController(api: api, storage: storage);
  runApp(IsiKaybiApp(controller: controller));
}

class IsiKaybiApp extends StatefulWidget {
  const IsiKaybiApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<IsiKaybiApp> createState() => _IsiKaybiAppState();
}

class _IsiKaybiAppState extends State<IsiKaybiApp> {
  @override
  void initState() {
    super.initState();
    widget.controller.bootstrap();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'TermoLab',
          debugShowCheckedModeBanner: false,
          locale: const Locale('tr', 'TR'),
          supportedLocales: const [Locale('tr', 'TR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: widget.controller.themeMode,
          home: _buildHome(),
        );
      },
    );
  }

  Widget _buildHome() {
    switch (widget.controller.stage) {
      case AppStage.loading:
        return const Scaffold(
          body: SafeArea(
            child: ResponsiveContainer(child: SkeletonCardList(count: 3)),
          ),
        );
      case AppStage.auth:
        return AuthFlowScreen(controller: widget.controller);
      case AppStage.onboarding:
        return OnboardingScreen(controller: widget.controller);
      case AppStage.main:
        return MainShell(controller: widget.controller);
    }
  }
}
