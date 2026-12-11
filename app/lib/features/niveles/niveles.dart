import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/economy/economy_names.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/guias/guias.dart';
import '../../core/progress/player_level.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/game_image.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/app_background.dart';

/// El sello (moneda) de un nivel; si el servidor no tiene sello para ese
/// nivel, el número en un círculo como antes. [numero] agrega el número
/// chiquito en la esquina.
class SelloNivel extends StatelessWidget {
  const SelloNivel({
    super.key,
    required this.nivel,
    this.size = 44,
    this.numero = true,
    this.apagado = false,
  });

  final int nivel;
  final double size;
  final bool numero;

  /// Todavía no llegó: se ve gris.
  final bool apagado;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final info = AppScope.maybeOf(context)?.config.economy.nivel(nivel);
    final sello = info?.sello;
    Widget dibujo = sello == null
        ? Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: playful ? PlayfulColors.purple : Colors.white,
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.gold,
                width: playful ? 2.5 : 1,
              ),
            ),
            child: Text(
              '$nivel',
              style: TextStyle(
                fontSize: size * 0.45,
                fontWeight: FontWeight.w700,
                color: playful ? Colors.white : AppColors.gold,
              ),
            ),
          )
        : SizedBox.square(
            dimension: size,
            child: GameImage(sello, filterQuality: FilterQuality.high),
          );
    if (apagado) {
      dibujo = Opacity(
        opacity: 0.45,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.33, 0.33, 0.33, 0, 0, //
            0.33, 0.33, 0.33, 0, 0,
            0.33, 0.33, 0.33, 0, 0,
            0, 0, 0, 1, 0,
          ]),
          child: dibujo,
        ),
      );
    }
    if (!numero || sello == null) return dibujo;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: dibujo),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: PlayfulColors.purple,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                '$nivel',
                style: TextStyle(
                  color: Colors.white,
                  shadows: Halo.sin,
                  fontSize: (size * 0.26).clamp(9.0, 14.0),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tu nivel: el sello grande, qué significa, cuántos Pasos tienes y cuántos
/// faltan, y el botón para ver todos. La primera vez explica cómo funciona
/// (guias.json → «niveles»).
Future<void> mostrarMiNivel(BuildContext context) async {
  final app = AppScope.of(context);
  await _ayudaPrimeraVez(context, app);
  if (!context.mounted) return;
  final l = app.level;
  final names = app.config.economy;
  final info = names.nivel(l.level);
  final ver = await showDialog<bool>(
    context: context,
    builder: (ctx) => _Ventana(
      children: [
        SelloNivel(nivel: l.level, size: 120, numero: false),
        const SizedBox(height: 10),
        _Titulo(
          Interfaz.f('niveles.niveles.nivel', 'Nivel {1}: {2}', [
            l.level,
            app.levelName,
          ]),
        ),
        if (info != null && info.texto.isNotEmpty) ...[
          const SizedBox(height: 6),
          _Texto(info.texto),
        ],
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: l.progress,
            minHeight: 14,
            backgroundColor: AppColors.apagado,
            color: PlayfulColors.purple,
          ),
        ),
        const SizedBox(height: 6),
        _Texto(
          Interfaz.f(
            'niveles.niveles.tienes_te_faltan_para',
            'Tienes {1} {2}. Te faltan {3} para {4}.',
            [l.steps, names.steps, l.toNext, names.levelName(l.level + 1)],
          ),
        ),
        const SizedBox(height: 4),
        _Texto(
          Interfaz.f(
            'niveles.niveles.ganas_jugando_leyendo_la_biblia_y',
            'Ganas {1} jugando, leyendo la Biblia y completando misiones.',
            [names.steps],
          ),
          suave: true,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BotonServidor(
              id: 'niveles.ver_todos_los_niveles',
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(
                  Interfaz.t(
                    'niveles.ver_todos_los_niveles_2',
                    'Ver todos los niveles',
                  ),
                ),
              ),
            ),
            BotonServidor(
              id: 'niveles.cerrar',
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(Interfaz.t('niveles.cerrar_4', 'Cerrar')),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  if (ver == true && context.mounted) await mostrarTodosLosNiveles(context);
}

/// Todos los niveles con su sello: los alcanzados en color, los que faltan
/// en gris. Se toca cada uno para leer qué significa.
Future<void> mostrarTodosLosNiveles(BuildContext context) {
  final app = AppScope.of(context);
  final names = app.config.economy;
  final actual = app.level.level;
  final total = names.niveles.isNotEmpty
      ? names.niveles.length
      : names.levels.length;
  return showDialog<void>(
    context: context,
    builder: (ctx) => _Ventana(
      children: [
        _Titulo(Interfaz.t('niveles.niveles.los_niveles', 'Los niveles')),
        const SizedBox(height: 10),
        Flexible(
          child: GridView.count(
            shrinkWrap: true,
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
            children: [
              for (var n = 1; n <= total; n++)
                BotonServidor(
                  id: 'niveles.toque_toque',
                  child: GestureDetector(
                    onTap: () => _verUno(ctx, names, n, actual),
                    child: Column(
                      children: [
                        Expanded(
                          child: SelloNivel(
                            nivel: n,
                            size: 70,
                            apagado: n > actual,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          names.levelName(n),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: n == actual
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: n > actual
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: BotonServidor(
            id: 'niveles.cerrar_2',
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(Interfaz.t('niveles.cerrar_5', 'Cerrar')),
            ),
          ),
        ),
      ],
    ),
  );
}

void _verUno(BuildContext context, EconomyNames names, int n, int actual) {
  final info = names.nivel(n);
  final desde = PlayerLevel.startOf(n);
  unawaited(
    showDialog<void>(
      context: context,
      builder: (ctx) => _Ventana(
        children: [
          SelloNivel(nivel: n, size: 110, numero: false, apagado: n > actual),
          const SizedBox(height: 10),
          _Titulo(
            Interfaz.f('niveles.niveles.nivel_2', 'Nivel {1}: {2}', [
              n,
              names.levelName(n),
            ]),
          ),
          if (info != null && info.texto.isNotEmpty) ...[
            const SizedBox(height: 6),
            _Texto(info.texto),
          ],
          const SizedBox(height: 8),
          _Texto(
            n <= actual
                ? Interfaz.t(
                    'niveles.niveles.ya_llegaste_a_este_nivel',
                    '¡Ya llegaste a este nivel!',
                  )
                : Interfaz.f(
                    'niveles.niveles.se_llega_con',
                    'Se llega con {1} {2}.',
                    [desde, names.steps],
                  ),
            suave: true,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: BotonServidor(
              id: 'niveles.cerrar_3',
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(Interfaz.t('niveles.cerrar_6', 'Cerrar')),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _ayudaPrimeraVez(BuildContext context, AppState app) async {
  final usuario = app.auth.currentUser?.id;
  if (usuario == null) return;
  await Guias.cargar();
  final ayuda = Guias.ayuda('niveles');
  if (ayuda == null || await Guias.yaVista(usuario, 'niveles', ayuda.version)) {
    return;
  }
  await Guias.marcarVista(usuario, 'niveles', ayuda.version);
  if (context.mounted) await mostrarGuia(context, ayuda.pasos);
}

class _Ventana extends StatelessWidget {
  const _Ventana({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      backgroundColor: const Color(0xFFFFFBF3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: AppColors.textPrimary,
    ),
  );
}

class _Texto extends StatelessWidget {
  const _Texto(this.texto, {this.suave = false});

  final String texto;
  final bool suave;

  @override
  Widget build(BuildContext context) => Text(
    texto,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: suave ? 13 : 15,
      color: suave ? AppColors.textSecondary : AppColors.textPrimary,
    ),
  );
}
