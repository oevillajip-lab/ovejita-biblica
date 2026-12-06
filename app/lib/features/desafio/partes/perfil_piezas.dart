// Perfil de un jugador: sus piezas (código, rebaño, datos, juegos).
part of '../perfil_jugador_screen.dart';

/// Código del jugador (#OVI-XXXX) para que lo busquen, con botón de copiar.
class _Codigo extends StatelessWidget {
  const _Codigo({required this.codigo, required this.e});

  final String codigo;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: e.tarjeta(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Interfaz.t(
                  'desafio.perfil_jugador_screen.codigo_de_jugador',
                  'Código de jugador',
                ),
                style: e.suave,
              ),
              Text(
                '#$codigo',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: e.texto,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: AppButton(
              id: 'desafio.perfil_jugador_screen.copiar',
              label: Interfaz.t(
                'desafio.perfil_jugador_screen.copiar_2',
                'Copiar',
              ),
              color: PlayfulColors.blue,
              compact: true,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: '#$codigo'));
                if (context.mounted) {
                  showGameToast(
                    context,
                    Interfaz.f(
                      'desafio.perfil_piezas.codigo_copiado',
                      'Código copiado: #{1}',
                      [codigo],
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// Cuenta por juego: la portada de cada juego, su nombre y el número.
class _PorJuego extends StatelessWidget {
  const _PorJuego({required this.cuenta, required this.e});

  final Map<String, dynamic> cuenta;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => GrillaJuegos(
    juegos: JuegoDesafio.values,
    alto: 0.72,
    portada: (j) => PortadaJuego(
      juego: j,
      debajo: Text(
        numeroCorto((cuenta[j.id] as num?)?.toInt() ?? 0),
        maxLines: 1,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: e.texto,
        ),
      ),
    ),
  );
}

/// El rebaño del jugador: sello y nombre; al tocarlo se abre su ficha.
class _SuRebano extends StatelessWidget {
  const _SuRebano({required this.datos, required this.e});

  final Map<String, dynamic> datos;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) {
    final rango = (datos['rango'] as num?)?.toInt() ?? 1;
    return BotonServidor(
      id: 'desafio.perfil_jugador_screen.toque_assets_rebanos_rango_rango_p',
      child: GestureDetector(
        onTap: () => abrirRebano(context, (datos['id'] as num).toInt()),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: e.tarjeta(),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: GameImage('assets/rebanos/rango-$rango.png'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Interfaz.t(
                        'desafio.perfil_jugador_screen.rebano',
                        'Rebaño',
                      ),
                      style: e.suave,
                    ),
                    Text(
                      '${datos['nombre']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: e.nombre,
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

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.valor, required this.e});

  final String titulo;
  final String valor;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: e.suave),
      Text(
        valor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: e.texto,
        ),
      ),
    ],
  );
}

/// Lo que la ovejita lleva puesto, en chiquito y tocable: así quien mira el
/// perfil de otro puede preguntarse «¿qué es eso?», tocarlo y enterarse de
/// cómo se consigue. El texto («se gana completando Jueces») es contenido,
/// se escribe en accesorios.json sin compilar.
class _LoQueLleva extends StatelessWidget {
  const _LoQueLleva({required this.puestos});

  /// Lugar → id del accesorio, como lo guarda la mascota.
  final Map<String, String> puestos;

  @override
  Widget build(BuildContext context) {
    final listo = AccessoryCatalog.cached;
    if (listo != null) return _fila(context, listo);
    // Todavía sin catálogo: se pide y aparece cuando llega (el perfil ya se
    // ve mientras tanto).
    return FutureBuilder<AccessoryCatalog>(
      future: AccessoryCatalog.load(),
      builder: (context, snap) => snap.data == null
          ? const SizedBox.shrink()
          : _fila(context, snap.data!),
    );
  }

  Widget _fila(BuildContext context, AccessoryCatalog catalogo) {
    final cosas = [
      for (final id in puestos.values)
        ?switch (catalogo.byId(id)) {
          final Accessory a when a.slot != 'estante' => a,
          _ => null,
        },
    ];
    if (cosas.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        for (final a in cosas)
          BotonServidor(
            id: 'desafio.perfil_jugador_screen.lo_que_lleva',
            child: Tooltip(
              message: a.name,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => unawaited(_contar(context, a)),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image(
                    image: Recursos.instance.imagen(a.icono),
                    width: 40,
                    height: 40,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _contar(BuildContext context, Accessory a) => showGameDialog(
    context,
    title: a.name,
    message: [
      if (a.como.isNotEmpty) a.como,
      if (a.texto.isNotEmpty) a.texto,
    ].join('\n\n'),
    picture: Image(
      image: Recursos.instance.imagen(a.icono),
      width: 110,
      height: 110,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
  );
}
