/// Cuándo una pregunta de trivia necesita el ancho completo.
///
/// Con la ovejita al lado, a la burbuja de la pregunta le queda cerca de la
/// mitad del ancho de la pantalla. Una pregunta corta entra cómoda así, pero
/// una larga se parte en una docena de renglones y empuja las respuestas
/// fuera de la vista.
///
/// Pasado este largo, la pregunta se lleva todo el ancho y la ovejita baja
/// debajo.
library;

/// A partir de acá la pregunta no entra cómoda en media pantalla.
const largoPregunta = 80;

/// ¿Esta pregunta necesita el ancho completo?
bool preguntaLarga(String pregunta) => pregunta.length > largoPregunta;
