/// Personajes bíblicos del álbum. La imagen va sin texto y el nombre se
/// dibuja aparte como texto real (editable).
class Personaje {
  const Personaje(this.id, this.nombre);
  final String id;
  final String nombre;
  String get imagen => 'assets/personajes/$id.png';
}

const personajes = <Personaje>[
  Personaje('adan', 'Adán'),
  Personaje('eva', 'Eva'),
  Personaje('serpiente', 'La serpiente'),
  Personaje('noe', 'Noé'),
  Personaje('esposa_noe', 'Esposa de Noé'),
  Personaje('abraham', 'Abraham'),
  Personaje('sara', 'Sara'),
  Personaje('isaac', 'Isaac'),
  Personaje('jacob', 'Jacob'),
  Personaje('jose', 'José'),
  Personaje('jose_gobernador', 'José gobernador'),
  Personaje('moises_bebe', 'Moisés bebé'),
  Personaje('moises', 'Moisés'),
  Personaje('moises_tablas', 'Moisés con las tablas'),
  Personaje('aaron', 'Aarón'),
  Personaje('josue', 'Josué'),
  Personaje('debora', 'Débora'),
  Personaje('sanson', 'Sansón'),
  Personaje('rut', 'Rut'),
  Personaje('samuel_nino', 'Samuel niño'),
  Personaje('david_nino', 'David niño'),
  Personaje('goliat', 'Goliat'),
  Personaje('salomon', 'Rey Salomón'),
  Personaje('elias', 'Elías'),
  Personaje('isaias', 'Isaías'),
  Personaje('daniel', 'Daniel'),
  Personaje('jonas', 'Jonás'),
  Personaje('ester', 'Reina Ester'),
  Personaje('nehemias', 'Nehemías'),
  Personaje('angel_gabriel', 'Ángel Gabriel'),
  Personaje('maria', 'María'),
  Personaje('jose_esposo_de_maria', 'José, esposo de María'),
  Personaje('angel_cantor', 'Ángel cantor'),
  Personaje('pastor_belen', 'Pastor de Belén'),
  Personaje('jesus_bebe', 'Jesús bebé'),
  Personaje('sabio_oro', 'Sabio con oro'),
  Personaje('sabio_incienso', 'Sabio con incienso'),
  Personaje('sabio_mirra', 'Sabio con mirra'),
  Personaje('jesus_nino', 'Jesús niño'),
  Personaje('juan_bautista', 'Juan el Bautista'),
  Personaje('jesus', 'Jesús'),
  Personaje('pedro', 'Pedro'),
  Personaje('andres', 'Andrés'),
  Personaje('santiago_zebedeo', 'Santiago, hijo de Zebedeo'),
  Personaje('juan', 'Juan'),
  Personaje('felipe', 'Felipe'),
  Personaje('bartolome', 'Bartolomé (Natanael)'),
  Personaje('mateo', 'Mateo'),
  Personaje('tomas', 'Tomás'),
  Personaje('santiago_alfeo', 'Santiago, hijo de Alfeo'),
  Personaje('tadeo', 'Judas Tadeo'),
  Personaje('simon_zelote', 'Simón el Zelote'),
  Personaje('marta', 'Marta'),
  Personaje('maria_de_betania', 'María de Betania'),
  Personaje('lazaro', 'Lázaro'),
  Personaje('zaqueo', 'Zaqueo'),
  Personaje('jesus_resucitado', 'Jesús resucitado'),
  Personaje('matias', 'Matías'),
  Personaje('pablo', 'Pablo'),
];

/// Escenas completas (rompecabezas, historias, fondos).
const escenas = {
  'creacion': 'La creación',
  'eden': 'El jardín del Edén',
  'arca_noe': 'El arca de Noé',
  'babel': 'La torre de Babel',
};
