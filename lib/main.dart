import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/access_code_service.dart';
import 'services/biometric_service.dart';
import 'services/notification_service.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'views/home_view.dart';
import 'views/login_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notifications = NotificationService();
  await notifications.init();

  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthViewModel(
        codeService: AccessCodeService(),
        biometricService: BiometricService(),
        notificationService: notifications,
      ),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Control de acceso seguro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      initialRoute: '/login',
      routes: {
        '/login': (_) => const LoginView(),
        '/home': (_) => const HomeView(),
      },
    );
  }
}
