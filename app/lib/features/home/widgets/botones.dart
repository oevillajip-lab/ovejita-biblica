// Inicio: botones redondos, laterales, modos de juego y minijuegos.
part of '../home_screen.dart';

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Material(
      color: playful ? PlayfulColors.blue : Colors.white,
      shape: CircleBorder(
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: BotonServidor(
        id: 'home.botones.boton',
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: playful ? Colors.white : AppColors.gold),
          onPressed: onTap,
        ),
      ),
    );
  }
}

/// Tarjeta de un modo de juego: color fuerte con texto blanco y contorno.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.title,
    required this.subtitle,
    this.icon,
    this.picture,
    required this.color,
    required this.onTap,
    this.compacto = false,
    this.clave,
    this.fraseClave = 'frase',
  }) : assert(icon != null || picture != null);

  /// Modo del contenido (juegos.json, «modos»): si tiene escudo, el
  /// recuadro chico muestra el escudo grande (ya trae el nombre) y debajo
  /// una frase corta. Se cambian sin compilar.
  final String? clave;

  /// Qué frase usar del contenido («frase» o «frase_chicos»).
  final String fraseClave;

  /// Chico, para la fila de tres: sin subtítulo y con letra más chica.
  final bool compacto;

  final String title;
  final String subtitle;
  final IconData? icon;

  /// Dibujo en lugar del ícono (el emblema de la liga en Desafíos).
  final Widget? picture;
  final Color color;
  final VoidCallback onTap;

  Map? get _datos {
    final d = clave == null ? null : JuegosDatos.mapa('modos')[clave];
    return d is Map ? d : null;
  }

  String? get _escudo => _datos?['imagen'] as String?;

  /// La frase de abajo del escudo (null si este recuadro no lleva escudo).
  String? get fraseEscudo {
    final datos = _datos;
    if (!compacto || datos == null || _escudo == null) return null;
    return datos[fraseClave] as String? ??
        datos['frase'] as String? ??
        subtitle;
  }

  /// Letra de la frase: la misma para todos los recuadros de la fila.
  static TextStyle estiloFrase(bool playful) => TextStyle(
    fontSize: 13,
    fontWeight: playful ? FontWeight.w700 : FontWeight.w300,
    color: playful ? Colors.white : AppColors.textSecondary,
    shadows: playful
        ? const [
            Shadow(
              color: PlayfulColors.outline,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ]
        : null,
  );

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final bg = playful ? color : Colors.white;
    final fg = playful ? Colors.white : AppColors.textPrimary;
    final escudo = _escudo;
    if (compacto && escudo != null) {
      return _conEscudo(context, playful, bg, escudo, fraseEscudo!);
    }
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: BotonServidor(
        id: 'home.botones.toque_toque_2',
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.all(compacto ? 10 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (picture case final dibujo?)
                      SizedBox(width: 44, height: 44, child: dibujo)
                    else
                      Icon(
                        icon,
                        size: compacto ? 30 : 36,
                        color: playful ? Colors.white : AppColors.gold,
                      ),
                    const Spacer(),
                    // Chico: el título entra en una línea (se achica si hace
                    // falta) y no lleva subtítulo.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: playful
                          ? SceneText(
                              title,
                              fontSize: compacto ? 17 : 20,
                              textAlign: TextAlign.start,
                            )
                          : Text(
                              title,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: compacto ? 15 : 17,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                    ),
                    if (!compacto)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: playful
                              ? Colors.white
                              : AppColors.textSecondary,
                          shadows: playful
                              ? const [
                                  Shadow(
                                    color: PlayfulColors.outline,
                                    blurRadius: 2,
                                    offset: Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _ModeTile {
  /// Recuadro chico con escudo: el escudo centrado ocupando casi todo y la
  /// frase en una línea, chica y fina, del mismo tamaño que las de los
  /// otros recuadros de la fila (TamanoComun).
  Widget _conEscudo(
    BuildContext context,
    bool playful,
    Color bg,
    String escudo,
    String frase,
  ) => Semantics(
    button: true,
    label: '$title. $frase',
    child: Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 3 : 1,
        ),
      ),
      child: BotonServidor(
        id: 'home.botones.toque_toque_3',
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ExcludeSemantics(child: GameImage(escudo)),
                      ),
                      if (clave case final juego?)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: EtiquetaEvento(juego: juego, tamano: 38),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                TextoUnaLinea(frase, estilo: _ModeTile.estiloFrase(playful)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Tarjeta chica de minijuego (grilla de 2 columnas).
class _MiniGameTile extends StatelessWidget {
  const _MiniGameTile({
    required this.juego,
    required this.title,
    required this.color,
    required this.picture,
    required this.onTap,
    this.cover,
    this.level,
    this.apagado,
    this.conCandado = false,
    this.nuevo = false,
  });

  /// Id del juego (para la etiqueta de evento «×3» o «Maratón»).
  final String juego;
  final String title;
  final Color color;
  final Widget picture;
  final VoidCallback onTap;

  /// Portada: ruta del contenido completa (assets/...) o relativa a
  /// assets/juegos/.
  final String? cover;
  final int? level;

  /// Si el servidor lo apagó: «Próximamente» o su aviso.
  final String? apagado;

  /// El cartel de [apagado] lleva el candado del juego delante (precio).
  final bool conCandado;

  /// Juego recién llegado: lleva la etiqueta «¡Nuevo!».
  final bool nuevo;

  @override
  Widget build(BuildContext context) {
    final apagado = this.apagado;
    final ruta = cover == null ? null : rutaDeJuego(cover!);
    final tarjeta = _tarjeta(ruta);
    return BotonServidor(
      id: 'home.botones.toque_toque_4',
      child: GestureDetector(
        onTap: onTap,
        child: apagado == null
            ? tarjeta
            : Stack(
                children: [
                  // Apagado: en grises y con su cartel.
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix([
                      0.33, 0.33, 0.33, 0, 20, //
                      0.33, 0.33, 0.33, 0, 20, //
                      0.33, 0.33, 0.33, 0, 20, //
                      0, 0, 0, 1, 0, //
                    ]),
                    child: tarjeta,
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: PlayfulColors.outline,
                          width: 2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (conCandado) ...[
                            const IconoJuego(IconoJuego.candado, size: 20),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: TextoUnaLinea(
                              apagado,
                              estilo: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _tarjeta(String? ruta) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: PlayfulColors.outline, width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), offset: Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (ruta != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image(
                      image: Recursos.instance.imagen(ruta),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  )
                else
                  picture,
                if (level != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: PlayfulColors.outline,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        Interfaz.f('home.botones.nv', 'Nv {1}', [level]),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                if (nuevo)
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PlayfulColors.yellow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: PlayfulColors.outline,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        Interfaz.t('home.botones.nuevo', '¡Nuevo!'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                          color: PlayfulColors.outline,
                        ),
                      ),
                    ),
                  ),
                // Premio extra o maratón del servidor.
                Positioned(
                  top: 0,
                  left: 0,
                  child: EtiquetaEvento(juego: juego, tamano: 44),
                ),
              ],
            ),
          ),
          SceneText(title, fontSize: 16, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Borde de las tarjetas según el estilo.
BoxDecoration _cardDecoration(bool playful, {double radius = 30}) =>
    BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: playful ? PlayfulColors.outline : AppColors.goldSoft,
        width: playful ? 3 : 1,
      ),
    );

/// Un botón redondo de la cabecera, más chico.
class _Chico extends StatelessWidget {
  const _Chico({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 42, height: 42, child: FittedBox(child: child));
}
