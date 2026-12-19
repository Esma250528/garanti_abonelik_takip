import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/notification_service.dart';

void main() {
  runApp(const GarantiAbonelikApp());
}

class GarantiAbonelikApp extends StatelessWidget {
  const GarantiAbonelikApp({super.key, this.notifier});

  /// Testlerde sahte bildirim servisi vermek için; normalde null.
  final ItemNotifier? notifier;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Garanti & Abonelik Takip',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(),
      home: HomeScreen(notifier: notifier),
    );
  }

  /// Tüm ekranlarda ortak, sade ve ferah görünüm.
  ThemeData _buildTheme() {
    final scheme = ColorScheme.fromSeed(seedColor: Colors.teal);
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );

    return ThemeData(
      colorScheme: scheme,
      // Kartlar beyaz, zemin hafif tonlu: kartlar zeminden net ayrılır.
      scaffoldBackgroundColor: scheme.surfaceContainerLow,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surfaceContainerLow,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: rounded,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: rounded,
      ),
    );
  }
}
