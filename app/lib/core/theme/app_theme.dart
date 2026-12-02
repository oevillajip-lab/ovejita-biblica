import 'package:material_ui/material_ui.dart';

import '../profile/age_group.dart';
import 'app_colors.dart';
import 'app_style.dart';
import 'app_typography.dart';
import '../ui/glifo.dart';

/// Tema de la app. Claro, minimalista y con detalles dorados finos.
/// Cambia de tipografía y tamaño de botones según el rango de edad.
abstract final class AppTheme {
  static const radius = 16.0;

  static ThemeData forAgeGroup(AgeGroup group) {
    final isKid = group.isKid;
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
      side: const BorderSide(color: AppColors.gold, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      extensions: [AppStyleData(AppStyle.forAgeGroup(group))],
      // Volver y cerrar de las barras: los dibujos del juego, no los del
      // sistema.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const GlifoIcon(Glifo.atras),
        closeButtonIconBuilder: (_) => const GlifoIcon(Glifo.cerrar),
        drawerButtonIconBuilder: (_) => const GlifoIcon(Glifo.ajustes),
        endDrawerButtonIconBuilder: (_) => const GlifoIcon(Glifo.ajustes),
      ),
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: AppTypography.familyFor(group),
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
          side: const BorderSide(color: AppColors.goldSoft),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.background,
          minimumSize: Size.fromHeight(minButtonHeight),
          shape: goldBorder,
          side: const BorderSide(color: AppColors.gold, width: 1.5),
          textStyle: TextStyle(
            fontFamily: AppTypography.familyFor(group),
            fontSize: isKid ? 20 : 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.gold,
          textStyle: TextStyle(
            fontFamily: AppTypography.familyFor(group),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconTheme: const IconThemeData(color: AppColors.gold),
    );
  }
}
