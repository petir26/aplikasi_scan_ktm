import 'package:flutter/material.dart';

import 'screens/home_session_screen.dart';

void main() => runApp(const KtmScannerApp());

class KtmScannerApp extends StatelessWidget {
  const KtmScannerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'KTM Scan',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087E8B)),
      scaffoldBackgroundColor: const Color(0xFFF4F7F8),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    home: const HomeSessionScreen(),
  );
}
