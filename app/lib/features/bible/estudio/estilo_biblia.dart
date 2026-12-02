import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';

/// Colores y tarjetas de la Biblia según el diseño activo: niños con
/// contorno oscuro grueso y colores vivos; mayores blanco con dorado fino.
class EstiloBiblia {
  const EstiloBiblia(this.ninos);

  factory EstiloBiblia.de(BuildContext context) =>
      EstiloBiblia(AppStyleData.of(context).isPlayful);

  final bool ninos;

  /// Papel de lectura (claro, letra oscura).
  static const papel = Color(0xFFFFFDF7);

  Color get texto => ninos ? PlayfulColors.outline : AppColors.textPrimary;
  Color get borde => ninos ? PlayfulColors.outline : AppColors.goldSoft;
  Color get acento => ninos ? PlayfulColors.orange : AppColors.gold;
  double get anchoBorde => ninos ? 2.5 : 1;

  /// Fondo de una palabra encontrada en el buscador.
  Color get resalte =>
      ninos ? PlayfulColors.yellow.withValues(alpha: 0.6) : AppColors.goldSoft;

  /// Número del versículo: círculo de color (niños) o dorado fino (mayores).
  Color get fondoNumero => ninos ? PlayfulColors.yellow : Colors.white;
  Color get textoNumero => ninos ? PlayfulColors.outline : AppColors.gold;

  BoxDecoration tarjeta({Color? color}) => BoxDecoration(
    color: color ?? Colors.white,
    borderRadius: BorderRadius.circular(ninos ? 18 : 14),
    border: Border.all(color: borde, width: anchoBorde),
  );

  TextStyle get titulo =>
      TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: texto);

  TextStyle get suave =>
      const TextStyle(fontSize: 13, color: AppColors.textSecondary);
}
