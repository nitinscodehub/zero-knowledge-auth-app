import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const ZKPApp());
}

class ZKPApp extends StatelessWidget {
  const ZKPApp({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF1A1A2E),
        primaryColor: const Color(0xFF00D9FF),
      ),
      home: DashboardScreen(authService: authService),
    );
  }
}