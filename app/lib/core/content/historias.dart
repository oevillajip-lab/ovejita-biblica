/// Mini historias para niños: escenas cortas con los personajes de cada zona.
/// Textos cortos y fáciles; más adelante tendrán voz.
class Momento {
  const Momento(this.texto, {this.quien, this.fondo});

  /// Personaje que habla (id de personajes.dart). Si es null, cuenta Ovi.
  final String? quien;
  final String texto;

  /// Fondo distinto para este momento (si no, el de la historia).
  final String? fondo;
}

class Historia {
  const Historia(this.zona, this.titulo, this.fondo, this.momentos);

  final String zona;
  final String titulo;
  final String fondo;
  final List<Momento> momentos;
}

/// Personajes que se descubren en cada zona del mapa, en orden.
const personajesPorZona = <String, List<String>>{
  'eden': ['adan', 'eva', 'serpiente'],
  'diluvio': ['noe', 'esposa_noe'],
  'abraham': ['abraham', 'sara', 'isaac', 'jacob'],
  'egipto': ['jose', 'jose_gobernador', 'moises_bebe'],
  'sinai': ['moises', 'moises_tablas'],
  'desierto': ['aaron', 'josue'],
  'jerico': ['debora', 'sanson', 'rut', 'samuel_nino'],
  'david': [
    'david_nino',
    'goliat',
    'salomon',
    'elias',
    'isaias',
    'daniel',
    'jonas',
    'ester',
    'nehemias',
  ],
  'belen': [
    'angel_gabriel',
    'maria',
    'jose_esposo_de_maria',
    'angel_cantor',
    'pastor_belen',
    'jesus_bebe',
    'sabio_oro',
    'sabio_incienso',
    'sabio_mirra',
  ],
  'galilea': [
    'jesus_nino',
    'juan_bautista',
    'jesus',
    'pedro',
    'andres',
    'santiago_zebedeo',
    'juan',
    'felipe',
    'bartolome',
    'mateo',
    'tomas',
    'santiago_alfeo',
    'tadeo',
    'simon_zelote',
    'marta',
    'maria_de_betania',
    'lazaro',
    'zaqueo',
  ],
  'pascua': ['jesus_resucitado', 'matias', 'pablo'],
};

const _z = 'assets/mapa/zonas';

const historias = <Historia>[
  Historia('eden', 'La creación', 'assets/escenas/eden.jpg', [
    Momento(
      'Al principio, Dios creó el cielo, la tierra, el sol, la luna y las estrellas.',
      fondo: 'assets/escenas/creacion.jpg',
    ),
    Momento(
      'También creó los peces, las aves y todos los animales. ¡Y vio que todo era bueno!',
      fondo: 'assets/escenas/creacion.jpg',
    ),
    Momento('¡Hola! Soy Adán. Dios me formó y me dio vida.', quien: 'adan'),
    Momento(
      'Y yo soy Eva. Dios nos puso en un jardín hermoso para cuidarlo.',
      quien: 'eva',
    ),
    Momento(
      'Dios les pidió no comer de un solo árbol. Pero una serpiente los engañó y no obedecieron.',
      quien: 'serpiente',
    ),
    Momento(
      'Aun así, Dios los siguió amando y cuidando. ¡Dios nunca deja de amarnos!',
    ),
  ]),
  Historia('diluvio', 'El arca de Noé', 'assets/escenas/arca_noe.jpg', [
    Momento('Noé amaba a Dios y le obedecía.'),
    Momento('Dios me pidió construir un barco enorme: ¡un arca!', quien: 'noe'),
    Momento(
      'Subimos con la familia y los animales, ¡de dos en dos!',
      quien: 'esposa_noe',
    ),
    Momento('Llovió muchos días, pero Dios cuidó a todos dentro del arca.'),
    Momento(
      'Cuando salió el sol, Dios prometió cuidar siempre la tierra.',
      quien: 'noe',
    ),
  ]),
  Historia('abraham', 'La promesa de Abraham', '$_z/03-abraham.webp', [
    Momento('Dios le dijo a Abraham: «Ve a la tierra que yo te mostraré».'),
    Momento(
      '¡Mira las estrellas! Dios me prometió una familia más grande que todas ellas.',
      quien: 'abraham',
    ),
    Momento(
      'Éramos viejitos, pero Dios cumplió: ¡nació nuestro hijo!',
      quien: 'sara',
    ),
    Momento('¡Hola! Soy Isaac. Mi nombre quiere decir «risa».', quien: 'isaac'),
    Momento(
      'Yo soy Jacob, hijo de Isaac. Dios también me cuidó en mi camino.',
      quien: 'jacob',
    ),
  ]),
  Historia('egipto', 'José en Egipto', '$_z/04-egipto.webp', [
    Momento('Soy José. Mi papá me regaló una túnica muy linda.', quien: 'jose'),
    Momento('Sus hermanos sintieron celos y José terminó lejos, en Egipto.'),
    Momento(
      'Pero Dios estaba conmigo. ¡Llegué a ser gobernador!',
      quien: 'jose_gobernador',
    ),
    Momento(
      'Guardé comida para todos y perdoné a mis hermanos.',
      quien: 'jose_gobernador',
    ),
    Momento(
      'Años después, una mamá puso a su bebé Moisés en una canastita en el río, y la princesa lo cuidó.',
      quien: 'moises_bebe',
    ),
  ]),
  Historia('sinai', 'Moisés y el monte Sinaí', '$_z/05-sinai.webp', [
    Momento(
      'Dios me habló desde una zarza que ardía y no se quemaba.',
      quien: 'moises',
    ),
    Momento(
      'Me pidió sacar a su pueblo de Egipto. ¡Y Dios abrió el mar para pasar!',
      quien: 'moises',
    ),
    Momento(
      'En el monte Sinaí, Dios nos dio sus diez mandamientos.',
      quien: 'moises_tablas',
    ),
    Momento('Los mandamientos nos enseñan a amar a Dios y a los demás.'),
  ]),
  Historia('desierto', 'En el desierto', '$_z/06-desierto.webp', [
    Momento(
      'Soy Aarón, hermano de Moisés. Caminamos mucho tiempo por el desierto.',
      quien: 'aaron',
    ),
    Momento('Dios les daba pan del cielo, llamado maná, cada mañana.'),
    Momento(
      'Soy Josué. Dios me dijo: «Sé fuerte y valiente, yo estaré contigo».',
      quien: 'josue',
    ),
  ]),
  Historia('jerico', 'Jericó y los valientes', '$_z/07-jerico.webp', [
    Momento(
      'El pueblo marchó alrededor de Jericó siete días, tocando los cuernos.',
    ),
    Momento('¡Y los muros cayeron! Dios cumplió su promesa.'),
    Momento('Soy Débora. Ayudé al pueblo a escuchar a Dios.', quien: 'debora'),
    Momento('Soy Sansón. Dios me dio una fuerza muy grande.', quien: 'sanson'),
    Momento('Soy Rut. Le dije a Noemí: «Tu Dios será mi Dios».', quien: 'rut'),
    Momento(
      'Soy Samuel. Una noche Dios me llamó y le dije: «Habla, que te escucho».',
      quien: 'samuel_nino',
    ),
  ]),
  Historia('david', 'David y los profetas', '$_z/08-david.webp', [
    Momento(
      'Soy David, un pastorcito. Cuidaba las ovejas y le cantaba a Dios.',
      quien: 'david_nino',
    ),
    Momento('Un gigante llamado Goliat asustaba a todos.', quien: 'goliat'),
    Momento(
      'Yo no tuve miedo: confié en Dios, ¡y con mi honda ganamos!',
      quien: 'david_nino',
    ),
    Momento('Soy Salomón. Le pedí a Dios sabiduría.', quien: 'salomon'),
    Momento(
      'Soy Daniel. Oraba siempre, y Dios cerró la boca de los leones.',
      quien: 'daniel',
    ),
    Momento(
      'Soy Jonás. Un gran pez me tragó… ¡y Dios me dio otra oportunidad!',
      quien: 'jonas',
    ),
    Momento(
      'Soy la reina Ester. Fui valiente para ayudar a mi pueblo.',
      quien: 'ester',
    ),
  ]),
  Historia('belen', 'Nace Jesús', '$_z/09-belen.webp', [
    Momento(
      '¡Alégrate, María! Vas a tener un hijo y lo llamarás Jesús.',
      quien: 'angel_gabriel',
    ),
    Momento('Aquí está la sierva del Señor.', quien: 'maria'),
    Momento(
      'Viajamos a Belén y no había lugar para nosotros.',
      quien: 'jose_esposo_de_maria',
    ),
    Momento('Jesús nació y lo acostaron en un pesebre.', quien: 'jesus_bebe'),
    Momento('¡Gloria a Dios en las alturas!', quien: 'angel_cantor'),
    Momento('¡Corrimos a ver al bebé!', quien: 'pastor_belen'),
    Momento(
      'Seguimos una estrella y le trajimos regalos: oro, incienso y mirra.',
      quien: 'sabio_oro',
    ),
  ]),
  Historia('galilea', 'Jesús y sus amigos', '$_z/10-galilea.webp', [
    Momento(
      'Cuando Jesús era niño, crecía en sabiduría y en amor.',
      quien: 'jesus_nino',
    ),
    Momento('¡Preparen el camino del Señor!', quien: 'juan_bautista'),
    Momento(
      'Vengan conmigo, y los haré pescadores de personas.',
      quien: 'jesus',
    ),
    Momento('Soy Pedro. Dejé mis redes y seguí a Jesús.', quien: 'pedro'),
    Momento(
      'Soy Zaqueo. Me subí a un árbol para verlo, ¡y Jesús vino a mi casa!',
      quien: 'zaqueo',
    ),
    Momento('Dejen que los niños vengan a mí.', quien: 'jesus'),
  ]),
  Historia('pascua', '¡Jesús vive!', '$_z/11-pascua.webp', [
    Momento('Jesús dio su vida por amor a todos nosotros.'),
    Momento('Al tercer día, unas mujeres fueron a la tumba… ¡y estaba vacía!'),
    Momento('¡No tengan miedo! Estoy vivo.', quien: 'jesus_resucitado'),
    Momento(
      'Vayan y cuenten a todos lo mucho que Dios los ama.',
      quien: 'jesus_resucitado',
    ),
    Momento(
      'Soy Pablo. Viajé y escribí cartas para contar de Jesús.',
      quien: 'pablo',
    ),
  ]),
];
