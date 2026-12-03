import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_style.dart';
import 'app_typography.dart';
import 'temas.dart';

/// Tema de Flutter armado con el tema del juego que eligió el jugador
/// (core/theme/temas.dart): estilo, colores, letra y tamaño de botones.
abstract final class AppTheme {
  static const radius = 16.0;

  static ThemeData de(Tema tema) {
    final isKid = tema.colorido;
    final familia = AppTypography.familyFor(tema.estilo);
    final minButtonHeight = isKid ? 64.0 : 48.0;

    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.gold,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.gold,
          surface: AppColors.background,
          onSurface: AppColors.textPrimary,
          error: AppColors.error,
        );

    final goldBorder = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: AppColors.gold, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      extensions: [AppStyleData(tema.estilo)],
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: familia,
      appBarTheme: AppBarTheme(
        backgroundColor: isKid ? Colors.transparent : AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: AppColors.goldSoft),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.background,
          minimumSize: Size.fromHeight(minButtonHeight),
          shape: goldBorder,
          side: BorderSide(color: AppColors.gold, width: 1.5),
          textStyle: TextStyle(
            fontFamily: familia,
            fontSize: isKid ? 20 : 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.gold,
          textStyle: TextStyle(
            fontFamily: familia,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconTheme: IconThemeData(color: AppColors.gold),
    );
  }
}
