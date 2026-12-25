'use strict';
// =====================================================================
// Crucigrama bíblico — un crucigrama de verdad: palabras cruzadas, con su
// número, horizontales y verticales, y una pista por palabra («Monte donde
// murió el rey Saúl» → GILBOA).
//
// Sin teclado. Abajo hay un BANCO DE LETRAS grandes para tocar: las que le
// faltan a la palabra elegida, revueltas, más algunas de sobra para que no
// sea ponerlas en fila. Se toca una letra y cae en la casilla; se toca una
// casilla puesta y la letra vuelve al banco.
//
// Todo entra en la primera pantalla y nunca hay que deslizar: arriba la
// grilla, debajo la pista de la palabra elegida (una sola a la vez, por eso
// no hace falta una lista larga) y abajo el banco.
//
// Dos cosas que un crucigrama de papel no tiene:
//  1. LA CASCADA. Completar una palabra DESTAPA UNA LETRA en cada palabra que
//     la cruza (además de la del cruce, que se comparte siempre). Así una
//     sola acertada afloja dos o tres, y si con esa letra alguna queda
//     completa se cierra sola y reparte las suyas: la cascada encadena.
//  2. EL VERSÍCULO. La ayuda muestra el versículo de verdad donde aparece la
//     palabra, con ella tapada. Se aprende jugando. Las pocas palabras sin
//     versículo (nombres de libros) revelan una letra en su lugar. Cada
//     ayuda se cuenta y pesa en el desempate del desafío.
//
// Las pistas y los versículos salen del servidor (juegos.json → crucigrama),
// así que cambiarlos no necesita compilar.
// Al final: palabras completas → estrellas (todas = {e3} y sube de nivel).
// Premio: 3 espigas por palabra y 1 talento si las completa todas.
// =====================================================================
(() => {
  const R = Ovi.R;
  const D = () => (R.datos && R.datos.crucigrama) || {};
  const ajustes = () => (Ovi.datos.ajustes || {}).crucigrama || {};
  const num = (v, si) => (Number.isFinite(Number(v)) ? Number(v) : si);
  // En un desafío el nivel lo pone el servidor, el mismo para los dos. Si
  // cada uno usara el suyo jugarían crucigramas distintos (uno más grande y
  // con más palabras) y comparar las marcas no valdría nada.
  const nivel = () => Math.max(1, (Ovi.modo() === 'desafio'
    ? Number(Ovi.desafio.nivel) || 1
    : Ovi.datos.nivel) | 0);
  const edad = () => Math.max(0, Math.min(3, Ovi.datos.edad | 0));

  // Los más chiquitos (edad 0) juegan aparte: siempre 4 palabras cortas
  // (hasta 6 letras), grilla chica para que las casillas salgan grandes y
  // ninguna letra de sobra en el banco. Los demás crecen con el nivel.
  const chiquitos = () => edad() === 0;
  const cuantas = () => (chiquitos()
    ? 4
    : Math.min(num(ajustes().tope_palabras, 10), 5 + Math.floor((nivel() - 1) / 2)));
  const ladoMax = () => (chiquitos()
    ? 9
    : Math.min(13, num(ajustes().grilla, 9) + Math.floor(nivel() / 4)));
  const largoMax = () => (chiquitos() ? 6 : 11);
  // Letras de sobra en el banco: ninguna para los chiquitos.
  const sobras = () => (chiquitos() ? 0 : Math.min(4, 2 + Math.floor(nivel() / 4)));
  // Pensar una pista lleva más que buscar una palabra en una sopa: unos 35
  // segundos por palabra, y 45 para los chiquitos.
  const segundos = () => Math.max(90, Math.min(300,
    num(ajustes().segundos, 60) + cuantas() * (chiquitos() ? 45 : 35) - nivel()));

  const COLORES = [0xFFC93C, 0x6BCB4B, 0x4FC3F7, 0xFF8A65, 0xBA68C8, 0x4DB6AC, 0xF06292, 0x9CCC65, 0x7986CB, 0xFFB74D];
  const CREMA = 0xFFF6D8, TINTA = 0x2E2A28, CASILLA = 0xFFFFFF;
  const ELEGIDA = 0xFFF0B8, CRUCE = 0xD7F2C8, HECHA = 0xE8F5E0;
  const ABC = 'AEIOUBCDFGHJLMNPRSTVZ';

  // Sin tildes y en mayúsculas: así van las letras en la grilla (en la pista
  // y en el versículo se leen con tilde, como se escriben).
  const pelar = (p) => p.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toUpperCase();

  // Cómo termina la partida. El texto sale de las palabras completas, NO de
  // las estrellas: con 1 de 7 no se llega a una estrella, pero decir «no
  // completaste ninguna» cuando completaste una es mentira.
  function resultado(h, total) {
    const todas = total > 0 && h >= total;
    const estrellas = todas ? 3 : (h * 3 >= total * 2 ? 2 : (h >= 1 ? 1 : 0));
    const titulo = todas ? '¡Completaste todas!'
      : (h === 0 ? 'No completaste ninguna' : 'Completaste ' + h + ' de ' + total);
    return { estrellas, titulo, todas };
  }

  // Todas las palabras con pista, sin repetir. Una palabra sin pista no puede
  // entrar en un crucigrama, por más que esté en la sopa.
  function bolsa() {
    const pistas = D().pistas || {}, versiculos = D().versiculos || {};
    const vistas = new Set(), lista = [];
    for (const [texto, pista] of Object.entries(pistas)) {
      const letras = pelar(texto);
      if (letras.length < 3 || !pista || vistas.has(letras)) continue;
      vistas.add(letras);
      lista.push({ texto, letras, pista, versiculo: versiculos[texto] || null });
    }
    return lista;
  }

  function revolver(lista) {
    const v = lista.slice();
    for (let i = v.length - 1; i > 0; i--) {
      const j = Math.floor(Ovi.azar() * (i + 1));
      [v[i], v[j]] = [v[j], v[i]];
    }
    return v;
  }

  // ---- Armado de la grilla ----
  // Se pone la primera palabra en el medio y cada siguiente CRUZANDO a una ya
  // puesta en una letra que compartan. Las reglas son las de cualquier
  // crucigrama y están para que no aparezcan palabras pegadas que nadie
  // escribió: antes del principio y después del final tiene que haber hueco,
  // y una letra nueva no puede tener vecinas a los costados. Sin eso, dos
  // palabras paralelas forman un revoltijo de letras ilegible.
  function entra(g, n, letras, f, c, dir) {
    const L = letras.length;
    const df = dir === 'v' ? 1 : 0, dc = dir === 'h' ? 1 : 0;
    if (f < 0 || c < 0 || f + df * (L - 1) >= n || c + dc * (L - 1) >= n) return null;
    // Hueco antes y después, o el borde.
    const af = f - df, ac = c - dc;
    if (af >= 0 && ac >= 0 && g[af][ac]) return null;
    const df2 = f + df * L, dc2 = c + dc * L;
    if (df2 < n && dc2 < n && g[df2][dc2]) return null;
    let cruces = 0;
    const celdas = [];
    for (let i = 0; i < L; i++) {
      const rr = f + df * i, cc = c + dc * i;
      const hay = g[rr][cc];
      if (hay) {
        if (hay !== letras[i]) return null;
        cruces++;
      } else {
        // Letra nueva: a los costados tiene que estar vacío, o se pega a otra
        // palabra y se lee cualquier cosa.
        const lf = dir === 'h' ? 1 : 0, lc = dir === 'h' ? 0 : 1;
        if (rr - lf >= 0 && cc - lc >= 0 && g[rr - lf][cc - lc]) return null;
        if (rr + lf < n && cc + lc < n && g[rr + lf][cc + lc]) return null;
      }
      celdas.push([rr, cc]);
    }
    return { celdas, cruces };
  }

  function poner(g, letras, celdas) {
    celdas.forEach(([f, c], i) => { g[f][c] = letras[i]; });
  }

  // Arma un crucigrama con las palabras que pueda. Devuelve null si no llegó
  // al mínimo pedido (el que llama vuelve a probar con otras).
  function armar(palabras, n, minimo) {
    const g = Array.from({ length: n }, () => new Array(n).fill(''));
    const puestas = [];
    const primera = palabras[0];
    const f0 = n >> 1, c0 = Math.max(0, (n - primera.letras.length) >> 1);
    const sitio = entra(g, n, primera.letras, f0, c0, 'h');
    if (!sitio) return null;
    poner(g, primera.letras, sitio.celdas);
    puestas.push({ ...primera, f: f0, c: c0, dir: 'h', celdas: sitio.celdas });

    for (const p of palabras.slice(1)) {
      if (puestas.length >= cuantasTope) break;
      const sitios = [];
      // Todos los cruces posibles con lo ya puesto.
      for (const q of puestas) {
        const dir = q.dir === 'h' ? 'v' : 'h';
        for (let i = 0; i < q.letras.length; i++) {
          for (let j = 0; j < p.letras.length; j++) {
            if (q.letras[i] !== p.letras[j]) continue;
            const [qf, qc] = q.celdas[i];
            const f = dir === 'v' ? qf - j : qf;
            const c = dir === 'h' ? qc - j : qc;
            const sitio = entra(g, n, p.letras, f, c, dir);
            if (sitio) sitios.push({ f, c, dir, celdas: sitio.celdas });
          }
        }
      }
      if (!sitios.length) continue;
      const s = sitios[Math.floor(Ovi.azar() * sitios.length)];
      poner(g, p.letras, s.celdas);
      puestas.push({ ...p, f: s.f, c: s.c, dir: s.dir, celdas: s.celdas });
    }
    if (puestas.length < minimo) return null;
    return recortar(g, n, puestas);
  }

  let cuantasTope = 10;

  // Deja la grilla del tamaño justo de lo que se usó: sin filas ni columnas
  // vacías alrededor, las casillas salen todo lo grandes que se pueda.
  function recortar(g, n, puestas) {
    let f1 = n, c1 = n, f2 = -1, c2 = -1;
    for (let f = 0; f < n; f++) {
      for (let c = 0; c < n; c++) {
        if (!g[f][c]) continue;
        if (f < f1) f1 = f;
        if (c < c1) c1 = c;
        if (f > f2) f2 = f;
        if (c > c2) c2 = c;
      }
    }
    if (f2 < 0) return null;
    const filas = f2 - f1 + 1, cols = c2 - c1 + 1;
    const nueva = Array.from({ length: filas }, (_, f) => g[f + f1].slice(c1, c2 + 1));
    for (const p of puestas) {
      p.f -= f1; p.c -= c1;
      p.celdas = p.celdas.map(([f, c]) => [f - f1, c - c1]);
    }
    // Numeración de crucigrama: se recorre de arriba abajo y de izquierda a
    // derecha, y cada casilla donde empieza una palabra se lleva el número
    // siguiente (las dos palabras que empiezan en la misma casilla comparten
    // número, como en el diario).
    let numero = 0;
    const numeros = new Map();
    for (let f = 0; f < filas; f++) {
      for (let c = 0; c < cols; c++) {
        const aqui = puestas.filter((p) => p.f === f && p.c === c);
        if (!aqui.length) continue;
        numero++;
        numeros.set(f + ',' + c, numero);
        for (const p of aqui) p.num = numero;
      }
    }
    // Primero las horizontales por número, después las verticales: el orden
    // en que se leen las pistas.
    puestas.sort((a, b) => (a.dir === b.dir ? a.num - b.num : (a.dir === 'h' ? -1 : 1)));
    return { grilla: nueva, filas, cols, palabras: puestas, numeros };
  }

  // Arma uno completo, reintentando con otras palabras si no llegó.
  function crucigrama(todas, cuantas, lado, largo) {
    cuantasTope = cuantas;
    const caben = todas.filter((p) => p.letras.length <= Math.min(largo, lado));
    if (caben.length < cuantas) return null;
    // Se apunta a «cuantas», pero no siempre entran todas cruzando: se
    // acepta un par menos antes que rendirse y dejar al jugador sin partida.
    const minimo = Math.max(4, Math.min(cuantas, cuantas - 2));
    for (let vuelta = 0; vuelta < 60; vuelta++) {
      // Más candidatas que palabras pedidas: muchas no van a encontrar cruce.
      const sueltas = revolver(caben).slice(0, cuantas * 6);
      // Las largas primero: son las que arman el esqueleto.
      sueltas.sort((a, b) => b.letras.length - a.letras.length);
      const hecho = armar(sueltas, lado, minimo);
      if (hecho && hecho.palabras.length >= minimo) return hecho;
    }
    return null;
  }

  function presentacion() {
    return {
      titulo: 'Crucigrama',
      referencia: 'Proverbios 2:4',
      historia: 'Búscala como a la plata, como a un tesoro escondido. Cada pista lleva a un nombre de la Biblia. Completa una y se destapa una letra en cada palabra que la cruza.',
      consejos: [
        ['toque', 'Toca una casilla para elegir la palabra, y después las letras de abajo.'],
        ['destello', 'Al completar una palabra se destapa una letra en cada vecina.'],
        ['luz', 'La ayuda te muestra el versículo donde aparece la palabra.'],
        ['reloj', 'Completa todas antes de que se acabe el tiempo.'],
        ['estrella_si', 'Todas las palabras: {e3} y subes de nivel.'],
      ],
      dibujo: 'assets/iconos/carta.png',
      alJugar: () => escena && escena.empezar(),
      rehacer: presentacion,
    };
  }

  let escena = null;

  class Crucigrama extends Phaser.Scene {
    constructor() { super('crucigrama'); }

    preload() {
      for (const [k, src] of Object.entries(R.img)) this.load.image(k, src);
      this.load.on('progress', (p) => Ovi.carga(p));
      this.load.on('loaderror', (f) => Ovi.enviar({ tipo: 'error', mensaje: 'no cargó ' + f.key }));
    }

    create() {
      Ovi.camara(this);
      escena = this;
      Ovi.horizontal(false);
      // Solo valen abierto suelto: adentro de la app los pone el servidor
      // (app_config.puntaje.crucigrama), que es el que recalcula y pone el tope.
      Ovi.pesos({ palabra: 50 });
      this.jugando = false;
      this.cosas = [];
      this.input.on('pointerdown', (p) => this.tocar(p));
      this.scale.on('resize', () => { if (this.jugando) this.dibujar(); });
      Ovi.alSalir(() => { this.jugando = false; });
      Ovi.alIniciar(() => Ovi.intro(presentacion()));
      Ovi.cargado();
      Ovi.intro(presentacion());
    }

    empezar() {
      const hecho = crucigrama(bolsa(), cuantas(), ladoMax(), largoMax());
      if (!hecho) { Ovi.aviso('No se pudo armar el crucigrama', 2); return; }
      this.grilla = hecho.grilla;
      this.filas = hecho.filas;
      this.cols = hecho.cols;
      this.numeros = hecho.numeros;
      this.palabras = hecho.palabras;
      // Las fichas de cada palabra se sortean ACÁ, una vez y en orden de
      // palabra: sus letras revueltas más las de sobra. Si se sortearan al
      // elegir la palabra, el azar dependería del orden en que cada uno toca
      // la pantalla y en un desafío los dos recibirían bancos distintos.
      this.palabras.forEach((p, i) => {
        p.color = COLORES[i % COLORES.length];
        p.hecha = false;
        const extra = [];
        for (let k = 0; k < sobras(); k++) {
          extra.push(ABC[Math.floor(Ovi.azar() * ABC.length)]);
        }
        p.fichas = revolver([...p.letras].concat(extra));
      });
      // Lo que el jugador puso, casilla por casilla.
      this.puesto = Array.from({ length: this.filas }, () => new Array(this.cols).fill(''));
      this.fijo = Array.from({ length: this.filas }, () => new Array(this.cols).fill(false));
      this.hechas = 0;
      this.ayudas = 0;
      this.resta = segundos();
      this.fin = false;
      this.inicio = Date.now();
      this.panel = null;
      this.temblor = 0;
      this.elegir(0);
      this.jugando = true;
    }

    // ---- Palabra elegida y banco ----
    elegir(i) {
      this.sel = Math.max(0, Math.min(this.palabras.length - 1, i));
      this.rehacerBanco();
      this.dibujar();
    }

    palabra() { return this.palabras[this.sel]; }

    // El banco sale de las fichas fijas de la palabra, sacando una por cada
    // letra ya puesta en sus casillas (venga de un cruce o del jugador). Así
    // el banco solo depende de lo que hay en la grilla, no del orden en que
    // se tocó: los dos jugadores de un desafío ven siempre lo mismo.
    rehacerBanco() {
      const p = this.palabra();
      if (!p) { this.banco = []; return; }
      const puestas = p.celdas.map(([f, c]) => this.puesto[f][c]).filter(Boolean);
      const quedan = p.fichas.slice();
      for (const l of puestas) {
        const i = quedan.indexOf(l);
        if (i >= 0) quedan.splice(i, 1);
      }
      this.banco = quedan.map((letra) => ({ letra }));
    }

    // ---- Dibujo ----
    // Arriba la grilla, debajo la pista y abajo el banco, los tres enteros.
    // La grilla se lleva lo que sobra después de reservar pista y banco, que
    // son los que necesitan una medida fija para poder tocarlos.
    medidas() {
      const W = Ovi.ancho(), H = Ovi.alto(), m = 10, top = 56;
      const libre = H - top - m * 2;
      // Banco: dos renglones como mucho, con las fichas lo más grandes que
      // entren a lo ancho.
      const fichas = Math.max(1, this.banco.length);
      const porFila = fichas <= 7 ? fichas : Math.ceil(fichas / 2);
      const filasBanco = fichas <= 7 ? 1 : 2;
      const ficha = Math.max(28, Math.min(64, Math.floor((W - m * 2 - (porFila - 1) * 6) / porFila)));
      const altoBanco = filasBanco * ficha + (filasBanco - 1) * 6;
      // Pista: dos renglones de texto más el botón de ayuda.
      const tamPista = Math.max(13, Math.min(21, Math.round(W / 20)));
      const altoPista = Math.round(tamPista * 2.5) + 10;
      // La grilla, con lo que queda, cuadrada por casilla. Casi siempre la
      // limita el ANCHO (una grilla de 9 en un teléfono de 390 da casillas de
      // 41), así que sobra alto: ese sobrante NO se deja arriba. El banco va
      // abajo del todo, donde llega el pulgar, la pista pegada encima de él y
      // la grilla centrada en lo que queda, para que no haya un hueco raro
      // entre la pista y el banco.
      const altoGrilla = Math.max(80, libre - altoBanco - altoPista - m * 2);
      const celda = Math.max(16, Math.min(
        Math.floor((W - m * 2) / this.cols),
        Math.floor(altoGrilla / this.filas)));
      const anchoG = celda * this.cols, altoG = celda * this.filas;
      const bancoY = H - m - altoBanco;
      const pistaY = bancoY - m - altoPista;
      const y0 = top + m + Math.max(0, (pistaY - m - (top + m) - altoG) / 2);
      return { W, H, m, top, celda, x0: (W - anchoG) / 2, y0, anchoG, altoG,
        pistaY, altoPista, tamPista, bancoY, ficha, porFila, filasBanco,
        bancoX: (W - (porFila * ficha + (porFila - 1) * 6)) / 2 };
    }

    dibujar() {
      for (const c of this.cosas) c.destroy();
      this.cosas = [];
      const add = (o) => { this.cosas.push(o); return o; };
      const M = this.medidas();
      this.M = M;
      const sel = this.palabra();
      const enSel = new Set((sel ? sel.celdas : []).map(([f, c]) => f + ',' + c));

      const fondo = add(this.add.graphics().setDepth(0));
      fondo.fillStyle(CREMA, 1);
      fondo.fillRect(0, 0, M.W, M.H);

      // Casillas: solo donde pasa alguna palabra.
      const g = add(this.add.graphics().setDepth(1));
      const r = Math.min(7, M.celda * 0.2);
      const tiembla = this.temblor > 0 ? Math.round(Math.sin(this.temblor * 40) * 3) : 0;
      for (let f = 0; f < this.filas; f++) {
        for (let c = 0; c < this.cols; c++) {
          if (!this.grilla[f][c]) continue;
          const x = M.x0 + c * M.celda + 1 + (enSel.has(f + ',' + c) ? tiembla : 0);
          const y = M.y0 + f * M.celda + 1;
          const dentro = enSel.has(f + ',' + c);
          g.fillStyle(this.fijo[f][c] ? (dentro ? CRUCE : HECHA) : (dentro ? ELEGIDA : CASILLA), 1);
          g.lineStyle(dentro ? 3 : 2, TINTA, dentro ? 0.55 : 0.2);
          g.fillRoundedRect(x, y, M.celda - 2, M.celda - 2, r);
          g.strokeRoundedRect(x, y, M.celda - 2, M.celda - 2, r);
        }
      }

      // Números de las palabras, chiquitos en la esquina.
      const tamNum = Math.max(7, Math.round(M.celda * 0.26));
      for (const [clave, n] of this.numeros) {
        const [f, c] = clave.split(',').map(Number);
        add(this.add.text(M.x0 + c * M.celda + 3, M.y0 + f * M.celda + 2, String(n),
          Ovi.letra({ fontSize: tamNum + 'px', color: '#8A8580', fontStyle: 'bold' }))
          .setOrigin(0, 0).setDepth(3));
      }

      // Letras puestas.
      const tamLetra = Math.round(M.celda * 0.56);
      for (let f = 0; f < this.filas; f++) {
        for (let c = 0; c < this.cols; c++) {
          const l = this.puesto[f][c];
          if (!l) continue;
          add(this.add.text(M.x0 + (c + 0.5) * M.celda + (enSel.has(f + ',' + c) ? tiembla : 0),
            M.y0 + (f + 0.52) * M.celda, l,
            Ovi.letra({ fontSize: tamLetra + 'px', fontStyle: 'bold',
              color: this.fijo[f][c] ? '#3D7A2A' : '#2E2A28' }))
            .setOrigin(0.5).setDepth(3));
        }
      }

      this.dibujarPista(add, M, sel);
      this.dibujarBanco(add, M);
      if (this.panel) this.dibujarPanel(add, M);
      this.tablero();
    }

    dibujarPista(add, M, sel) {
      if (!sel) return;
      const botonW = Math.round(M.altoPista * 0.82);
      const ancho = M.W - M.m * 2 - botonW - 8;
      const flecha = sel.dir === 'h' ? '→' : '↓';
      const texto = sel.num + ' ' + flecha + '  ' + sel.pista;
      const caja = add(this.add.graphics().setDepth(1));
      caja.fillStyle(0xFFFFFF, 1);
      caja.lineStyle(2, TINTA, 0.2);
      caja.fillRoundedRect(M.m, M.pistaY, ancho, M.altoPista, 10);
      caja.strokeRoundedRect(M.m, M.pistaY, ancho, M.altoPista, 10);
      const t = add(this.add.text(M.m + 10, M.pistaY + M.altoPista / 2, texto,
        Ovi.letra({ fontSize: M.tamPista + 'px', color: '#2E2A28',
          wordWrap: { width: ancho - 20 } }))
        .setOrigin(0, 0.5).setDepth(2));
      // Si la pista no entra en dos renglones, se achica hasta que entre.
      let tam = M.tamPista;
      while (t.height > M.altoPista - 8 && tam > 9) {
        tam -= 1;
        t.setFontSize(tam + 'px');
        t.setWordWrapWidth(ancho - 20);
      }
      // Botón de ayuda, al lado de la pista.
      this.botonAyuda = { x: M.W - M.m - botonW, y: M.pistaY, w: botonW, h: M.altoPista };
      const b = add(this.add.graphics().setDepth(1));
      b.fillStyle(0xFFE08A, 1);
      b.lineStyle(2, TINTA, 0.35);
      b.fillRoundedRect(this.botonAyuda.x, this.botonAyuda.y, botonW, M.altoPista, 10);
      b.strokeRoundedRect(this.botonAyuda.x, this.botonAyuda.y, botonW, M.altoPista, 10);
      const im = add(this.add.image(this.botonAyuda.x + botonW / 2, M.pistaY + M.altoPista / 2,
        'assets/juegos/objetos/lampara.png').setDepth(2));
      const cabe = Math.min(botonW, M.altoPista) * 0.62;
      im.setDisplaySize(cabe, cabe * im.height / im.width);
    }

    dibujarBanco(add, M) {
      this.fichas = [];
      this.banco.forEach((b, i) => {
        const fila = M.filasBanco === 1 ? 0 : Math.floor(i / M.porFila);
        const col = M.filasBanco === 1 ? i : i % M.porFila;
        const x = M.bancoX + col * (M.ficha + 6);
        const y = M.bancoY + fila * (M.ficha + 6);
        this.fichas.push({ i, x, y, w: M.ficha, h: M.ficha });
        const g = add(this.add.graphics().setDepth(1));
        g.fillStyle(0xFFFFFF, 1);
        g.lineStyle(2, TINTA, 0.3);
        g.fillRoundedRect(x, y, M.ficha, M.ficha, 9);
        g.strokeRoundedRect(x, y, M.ficha, M.ficha, 9);
        add(this.add.text(x + M.ficha / 2, y + M.ficha / 2 + 1, b.letra,
          Ovi.letra({ fontSize: Math.round(M.ficha * 0.5) + 'px', color: '#2E2A28', fontStyle: 'bold' }))
          .setOrigin(0.5).setDepth(2));
      });
    }

    // El panel del versículo: diseño del juego, no el aviso del navegador.
    dibujarPanel(add, M) {
      const ancho = M.W - M.m * 4;
      const g = add(this.add.graphics().setDepth(20));
      g.fillStyle(TINTA, 0.45);
      g.fillRect(0, 0, M.W, M.H);
      const t = add(this.add.text(M.W / 2, 0, this.panel.texto,
        Ovi.letra({ fontSize: '17px', color: '#2E2A28', align: 'center',
          wordWrap: { width: ancho - 40 } }))
        .setOrigin(0.5, 0).setDepth(22));
      const cita = add(this.add.text(M.W / 2, 0, this.panel.cita,
        Ovi.letra({ fontSize: '14px', color: '#8A8580', fontStyle: 'bold' }))
        .setOrigin(0.5, 0).setDepth(22));
      const pie = add(this.add.text(M.W / 2, 0, 'Tocá para seguir',
        Ovi.letra({ fontSize: '13px', color: '#8A8580' }))
        .setOrigin(0.5, 0).setDepth(22));
      const alto = 24 + cita.height + 10 + t.height + 14 + pie.height + 20;
      const y = Math.max(M.top + M.m, (M.H - alto) / 2);
      const caja = add(this.add.graphics().setDepth(21));
      caja.fillStyle(0xFFF6D8, 1);
      caja.lineStyle(3, TINTA, 0.5);
      caja.fillRoundedRect(M.m * 2, y, ancho, alto, 16);
      caja.strokeRoundedRect(M.m * 2, y, ancho, alto, 16);
      cita.setY(y + 20).setDepth(22);
      t.setY(y + 20 + cita.height + 10);
      pie.setY(y + alto - pie.height - 14);
    }

    // ---- Tocar ----
    tocar(p) {
      if (!this.jugando || this.fin) return;
      const M = this.M;
      if (!M) return;
      const x = p.worldX, y = p.worldY;
      if (this.panel) { this.panel = null; this.dibujar(); return; }
      const dentro = (b) => b && x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
      if (dentro(this.botonAyuda)) { this.ayudar(); return; }
      for (const f of this.fichas || []) {
        if (dentro(f)) { this.ponerLetra(f.i); return; }
      }
      // La grilla: elige la palabra de esa casilla, o saca la letra puesta.
      const c = Math.floor((x - M.x0) / M.celda), f = Math.floor((y - M.y0) / M.celda);
      if (f < 0 || f >= this.filas || c < 0 || c >= this.cols) return;
      if (!this.grilla[f][c]) return;
      const aqui = this.palabras.filter((q) => q.celdas.some(([qf, qc]) => qf === f && qc === c));
      if (!aqui.length) return;
      const sel = this.palabra();
      const esDeLaSel = sel && aqui.includes(sel);
      // Tocar una letra que puse (y no está fija) la devuelve al banco.
      if (esDeLaSel && this.puesto[f][c] && !this.fijo[f][c]) {
        this.sacarLetra(f, c);
        return;
      }
      // Tocando una casilla de la palabra elegida en un cruce, se pasa a la
      // que la cruza: así se cambia de horizontal a vertical sin más botones.
      const otra = aqui.find((q) => q !== sel && !q.hecha);
      const ir = esDeLaSel && otra ? otra : (aqui.find((q) => !q.hecha) || aqui[0]);
      Ovi.sonar('toque');
      this.elegir(this.palabras.indexOf(ir));
    }

    // Dónde cae la próxima letra: la primera casilla vacía de la palabra.
    hueco() {
      const p = this.palabra();
      if (!p) return null;
      for (const [f, c] of p.celdas) if (!this.puesto[f][c]) return [f, c];
      return null;
    }

    ponerLetra(i) {
      const b = this.banco[i];
      if (!b) return;
      const h = this.hueco();
      if (!h) return;
      const [f, c] = h;
      this.puesto[f][c] = b.letra;
      Ovi.sonar('toque');
      this.rehacerBanco();
      this.dibujar();
      if (!this.hueco()) this.revisar();
    }

    sacarLetra(f, c) {
      this.puesto[f][c] = '';
      Ovi.sonar('toque');
      this.rehacerBanco();
      this.dibujar();
    }

    // Palabra llena: o queda hecha, o las letras que puso el jugador vuelven
    // al banco (las de los cruces no se tocan: no son suyas).
    revisar() {
      const p = this.palabra();
      if (!p || p.hecha) return;
      const puso = p.celdas.map(([f, c]) => this.puesto[f][c]).join('');
      if (puso !== p.letras) {
        Ovi.sonar('tuf');
        Ovi.vibrar('golpe');
        this.temblor = 0.35;
        for (const [f, c] of p.celdas) {
          if (!this.fijo[f][c]) this.puesto[f][c] = '';
        }
        this.rehacerBanco();
        this.dibujar();
        return;
      }
      this.cerrar(p);
      Ovi.sonar('premio');
      Ovi.vibrar('suave');
      // Si alguna vecina quedó completa con la letra regalada, se cierra sola
      // y reparte las suyas: así la cascada encadena.
      let otra = true;
      while (otra) {
        otra = false;
        for (const q of this.palabras) {
          if (q.hecha) continue;
          const puso = q.celdas.map(([f, c]) => this.puesto[f][c]).join('');
          if (puso !== q.letras) continue;
          this.cerrar(q);
          otra = true;
        }
      }
      if (this.hechas >= this.palabras.length) {
        this.dibujar();
        Ovi.aviso('¡Completaste todas!', 1.2);
        this.time.delayedCall(900, () => this.terminar());
        return;
      }
      // Salta sola a la siguiente sin terminar: no hay que ir a buscarla.
      const sigue = this.palabras.findIndex((q) => !q.hecha);
      this.elegir(sigue >= 0 ? sigue : this.sel);
    }

    // Una palabra terminada: suma, sus letras quedan fijas (nadie se las puede
    // sacar sin querer) y REGALA UNA LETRA a cada palabra que la cruza.
    //
    // Eso último es la cascada, y es lo que un crucigrama de papel no tiene:
    // compartir la letra del cruce lo hace cualquiera, pero acá completar una
    // palabra además destapa una letra más en cada vecina, así que una sola
    // acertada afloja dos o tres. Si con esa letra alguna queda completa, se
    // cierra sola y regala las suyas: la cascada sigue.
    cerrar(p) {
      p.hecha = true;
      this.hechas++;
      for (const [f, c] of p.celdas) this.fijo[f][c] = true;
      Ovi.sumar('palabra');
      for (const q of this.palabras) {
        if (q === p || q.hecha) continue;
        if (!q.celdas.some(([f, c]) => p.celdas.some(([g, h]) => f === g && c === h))) continue;
        const hueco = q.celdas.findIndex(([f, c]) => !this.puesto[f][c]);
        if (hueco < 0) continue;
        const [f, c] = q.celdas[hueco];
        this.puesto[f][c] = q.letras[hueco];
        this.fijo[f][c] = true;
      }
    }

    // La ayuda: el versículo donde aparece la palabra, con ella tapada. Las
    // que no tienen (nombres de libros) revelan una letra. Cuenta igual.
    ayudar() {
      const p = this.palabra();
      if (!p || p.hecha) return;
      this.ayudas++;
      if (p.versiculo) {
        this.panel = { cita: p.versiculo.cita, texto: p.versiculo.texto };
        Ovi.sonar('toque');
        this.dibujar();
        return;
      }
      // Sin versículo: se pone una letra que falte, la primera.
      const h = this.hueco();
      if (!h) return;
      const [f, c] = h;
      const i = p.celdas.findIndex(([qf, qc]) => qf === f && qc === c);
      this.puesto[f][c] = p.letras[i];
      this.fijo[f][c] = true;
      Ovi.sonar('premio');
      this.rehacerBanco();
      this.dibujar();
      if (!this.hueco()) this.revisar();
    }

    update(t, dms) {
      if (!this.jugando || this.fin) return;
      const s = Math.min(0.05, dms / 1000);
      this.resta -= s;
      if (this.temblor > 0) {
        this.temblor -= s;
        this.dibujar();
      }
      this.tablero();
      if (this.resta <= 0) this.terminar();
    }

    tablero() {
      Ovi.tablero(
        Ovi.dato('puntos', this.hechas + ' / ' + this.palabras.length) +
        (this.ayudas ? Ovi.dato('luz', this.ayudas) : '<span>Nivel ' + nivel() + '</span>') +
        Ovi.dato('reloj', Math.max(0, Math.ceil(this.resta))));
    }

    terminar() {
      if (this.fin) return;
      this.fin = true;
      this.jugando = false;
      const h = this.hechas, total = this.palabras.length;
      const { estrellas, titulo: texto, todas } = resultado(h, total);
      Ovi.sonar(todas ? 'perfecto' : (estrellas >= 1 ? 'ganar' : 'perder'));
      Ovi.aviso(texto, 1.4);
      const ms = Date.now() - this.inicio;
      this.time.delayedCall(1400, () => {
        Ovi.fin({
          gano: estrellas >= 1,
          estrellas,
          nivel: todas ? nivel() + 1 : nivel(),
          espigas: h * 3,
          talentos: todas ? 1 : 0,
          titulo: texto,
          datos: { palabras: h, de: total, ayudas: this.ayudas },
          // El servidor compara: palabras, después menos tiempo, después
          // menos ayudas. Los segundos van como extra porque si extra queda
          // en 0 dos jugadores con las mismas palabras dan el mismo número y
          // empatan aunque uno haya tardado la mitad.
          marca: { ms, puntos: h,
            extra: Math.min(999, Math.round(ms / 1000)),
            completo: todas, datos: { palabras: h, ayudas: this.ayudas } },
          consejo: 'Completa una palabra: destapa una letra en cada vecina.',
        });
      });
    }
  }

  // El crucigrama está quieto: solo se redibuja al tocarlo. Así que se dibuja
  // a la resolución de verdad de la pantalla (hasta 3×) y las letras salen
  // nítidas, sin costarle nada al teléfono.
  Ovi.nitidez(3);
  Ovi.phaser({ backgroundColor: '#FFF6D8', scene: [Crucigrama] });
  // Para probar desde afuera (y para las pruebas del armado).
  window.oviPrueba = { escena: () => escena, crucigrama, armar, bolsa, pelar, resultado, entra,
    Crucigrama, cuantas, ladoMax, largoMax, sobras, segundos };
})();
