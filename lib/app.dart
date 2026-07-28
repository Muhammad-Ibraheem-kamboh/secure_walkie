import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

class SecureWalkieApp extends StatelessWidget {
  const SecureWalkieApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Secure Walkie',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.green),
      home: const HomeScreen(),
    );
  }
}
