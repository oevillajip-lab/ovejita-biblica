"""Preguntas y parejas propias de los 14 mundos nuevos.

Cada mundo listo necesita al menos 3 preguntas y 4 parejas (lo exige
map_test). Se corre una sola vez; después se editan en mapa.json.
"""

import json
from pathlib import Path

MAPA = Path(__file__).resolve().parent.parent / \
    "contenido/recursos/assets/mapa/mapa.json"


def p(pregunta, opciones, correcta, cita):
    return {"pregunta": pregunta, "opciones": opciones,
            "correcta": correcta, "cita": cita}


CONTENIDO = {
 "jacob": ([
   p("¿Qué soñó Jacob en Betel?", ["Una escalera al cielo", "Un barco",
     "Una tormenta", "Un león"], 0, "Génesis 28:12"),
   p("¿Por qué cambió Esaú su derecho de hijo mayor?",
     ["Por un plato de comida", "Por una oveja", "Por oro", "Por una casa"],
     0, "Génesis 25:33-34"),
   p("¿Qué nombre nuevo recibió Jacob?", ["Israel", "Abraham", "Pedro", "Moisés"],
     0, "Génesis 32:28"),
   p("¿Dónde conoció Jacob a Raquel?", ["Junto a un pozo", "En el mar",
     "En el templo", "En Egipto"], 0, "Génesis 29:10"),
 ], [
   {"a": "Jacob", "b": "Israel"}, {"a": "Esaú", "b": "El plato de lentejas"},
   {"a": "Betel", "b": "La escalera"}, {"a": "Raquel", "b": "El pozo"},
 ]),
 "jose": ([
   p("¿Qué le regaló Jacob a José?", ["Una túnica de colores", "Una espada",
     "Un caballo", "Una corona"], 0, "Génesis 37:3"),
   p("¿Qué significaban las siete vacas flacas?",
     ["Siete años de hambre", "Siete reyes", "Siete ríos", "Siete fiestas"],
     0, "Génesis 41:27"),
   p("¿Qué hizo José cuando volvió a ver a sus hermanos?",
     ["Los perdonó", "Los echó", "Los encerró", "Se escondió"],
     0, "Génesis 45:4-5"),
   p("¿A dónde se llevaron a José?", ["A Egipto", "A Babilonia", "A Roma",
     "A Jericó"], 0, "Génesis 37:28"),
 ], [
   {"a": "José", "b": "La túnica de colores"}, {"a": "Faraón", "b": "Los sueños"},
   {"a": "Egipto", "b": "Los graneros"}, {"a": "Los hermanos", "b": "El perdón"},
 ]),
 "tabernaculo": ([
   p("¿Qué se guardaba dentro del arca?", ["Las tablas de la ley", "Pan",
     "Monedas", "Agua"], 0, "Éxodo 25:16"),
   p("¿De qué era el candelabro del lugar santo?", ["De oro", "De barro",
     "De madera", "De piedra"], 0, "Éxodo 25:31"),
   p("¿Qué pasó cuando terminaron el tabernáculo?",
     ["La gloria de Dios lo llenó", "Se cayó", "Llovió", "Se fueron todos"],
     0, "Éxodo 40:34"),
   p("¿Quién usaba las ropas de sacerdote?", ["Aarón", "Josué", "David",
     "Noé"], 0, "Éxodo 28:1-2"),
 ], [
   {"a": "El arca", "b": "Las tablas"}, {"a": "El candelabro", "b": "La luz"},
   {"a": "Aarón", "b": "El sacerdote"}, {"a": "La nube", "b": "La gloria"},
 ]),
 "moab": ([
   p("¿Desde qué monte vio Moisés la tierra prometida?",
     ["El monte Nebo", "El Sinaí", "El Carmelo", "El Olivos"],
     0, "Deuteronomio 34:1"),
   p("¿Quién tomó el lugar de Moisés?", ["Josué", "Aarón", "Caleb", "Samuel"],
     0, "Deuteronomio 31:7"),
   p("¿Qué dice «Escucha, Israel»?",
     ["Que amemos a Dios con todo el corazón", "Que corramos",
      "Que guardemos oro", "Que construyamos"], 0, "Deuteronomio 6:5"),
   p("¿Qué dos caminos puso Moisés delante del pueblo?",
     ["Bendición y maldición", "Norte y sur", "Mar y desierto", "Día y noche"],
     0, "Deuteronomio 30:19"),
 ], [
   {"a": "Moisés", "b": "El monte Nebo"}, {"a": "Josué", "b": "Esfuérzate y sé valiente"},
   {"a": "Deuteronomio", "b": "La ley repetida"}, {"a": "Moab", "b": "Las llanuras"},
 ]),
 "samuel": ([
   p("¿Qué respondió Samuel cuando Dios lo llamó?",
     ["Habla, que tu siervo escucha", "No puedo", "Mañana", "¿Quién eres?"],
     0, "1 Samuel 3:10"),
   p("¿Quién fue el primer rey de Israel?", ["Saúl", "David", "Salomón",
     "Josué"], 0, "1 Samuel 10:1"),
   p("¿Qué le dijo Samuel a Saúl que vale más que una ofrenda?",
     ["Obedecer", "Correr", "Cantar", "Pelear"], 0, "1 Samuel 15:22"),
   p("¿Quién fue la mamá de Samuel?", ["Ana", "Rut", "Sara", "Raquel"],
     0, "1 Samuel 1:20"),
 ], [
   {"a": "Ana", "b": "La oración"}, {"a": "Samuel", "b": "Habla, Señor"},
   {"a": "Saúl", "b": "El primer rey"}, {"a": "El arca", "b": "Los filisteos"},
 ]),
 "salomon": ([
   p("¿Qué le pidió Salomón a Dios?", ["Sabiduría", "Oro", "Caballos",
     "Una corona"], 0, "1 Reyes 3:9"),
   p("¿Qué construyó Salomón en Jerusalén?", ["El templo", "Un barco",
     "Una muralla", "Un puente"], 0, "1 Reyes 6:1"),
   p("¿Quién vino de lejos a conocer su sabiduría?",
     ["La reina de Sabá", "El faraón", "Goliat", "Nabucodonosor"],
     0, "1 Reyes 10:1"),
   p("¿Cómo descubrió Salomón a la verdadera madre?",
     ["Porque prefirió que el bebé viviera", "Por su ropa", "Por su voz",
      "Por una carta"], 0, "1 Reyes 3:26"),
 ], [
   {"a": "Salomón", "b": "La sabiduría"}, {"a": "El templo", "b": "El cedro"},
   {"a": "La reina de Sabá", "b": "Los regalos"},
   {"a": "Las dos madres", "b": "El bebé"},
 ]),
 "reino-dividido": ([
   p("¿En cuántas partes se dividió el reino?", ["Dos", "Tres", "Cuatro",
     "Cinco"], 0, "1 Reyes 12:16-20"),
   p("¿Qué hizo Jeroboam para que no fueran a Jerusalén?",
     ["Dos becerros de oro", "Un muro", "Un río", "Una torre"],
     0, "1 Reyes 12:28"),
   p("¿Por qué el pueblo se enojó con Roboam?",
     ["Porque les respondió con dureza", "Porque se fue", "Porque cantó",
      "Porque era niño"], 0, "1 Reyes 12:13-14"),
   p("¿Qué rey del sur mandó maestros a enseñar la ley?",
     ["Josafat", "Acab", "Jeroboam", "Saúl"], 0, "2 Crónicas 17:7-9"),
 ], [
   {"a": "Roboam", "b": "El reino del sur"}, {"a": "Jeroboam", "b": "El reino del norte"},
   {"a": "Samaria", "b": "La capital del norte"},
   {"a": "Josafat", "b": "Los maestros de la ley"},
 ]),
 "isaias": ([
   p("¿Qué dijo Isaías cuando vio a Dios en el templo?",
     ["Aquí estoy, envíame a mí", "Me voy", "No sé hablar", "Tengo miedo"],
     0, "Isaías 6:8"),
   p("¿Qué significa Emanuel?", ["Dios con nosotros", "Rey fuerte",
     "Luz del cielo", "Buen pastor"], 0, "Isaías 7:14"),
   p("¿Qué hizo Ezequías con la carta del enemigo?",
     ["La extendió delante de Dios", "La rompió", "La quemó", "La escondió"],
     0, "2 Reyes 19:14"),
   p("¿Cuántos años más de vida recibió Ezequías?",
     ["Quince", "Dos", "Cuarenta", "Cien"], 0, "2 Reyes 20:6"),
 ], [
   {"a": "Isaías", "b": "Envíame a mí"}, {"a": "Emanuel", "b": "Dios con nosotros"},
   {"a": "Ezequías", "b": "La oración en el templo"},
   {"a": "El túnel", "b": "El agua de la ciudad"},
 ]),
 "jeremias": ([
   p("¿Qué le dijo Dios a Jeremías cuando se sintió muy joven?",
     ["No tengas miedo, yo estoy contigo", "Espera diez años", "Vuelve a casa",
      "Busca a otro"], 0, "Jeremías 1:8"),
   p("¿A quién fue a ver Jeremías para aprender una lección?",
     ["Al alfarero", "Al rey", "Al pescador", "Al pastor"],
     0, "Jeremías 18:3"),
   p("¿Dónde lo bajaron con sogas por decir la verdad?",
     ["A una cisterna", "A un barco", "A una cueva", "A un pozo de leones"],
     0, "Jeremías 38:6"),
   p("¿Qué escribió Jeremías que es nuevo cada mañana?",
     ["El amor de Dios", "El pan", "La lluvia", "El camino"],
     0, "Lamentaciones 3:22-23"),
 ], [
   {"a": "Jeremías", "b": "El profeta que lloró"},
   {"a": "El alfarero", "b": "La vasija"},
   {"a": "La cisterna", "b": "Las sogas"},
   {"a": "Lamentaciones", "b": "Nuevas cada mañana"},
 ]),
 "ezequiel": ([
   p("¿Junto a qué río vio Ezequiel la gloria de Dios?",
     ["El río Quebar", "El Jordán", "El Nilo", "El mar Rojo"],
     0, "Ezequiel 1:1"),
   p("¿Qué vio Ezequiel en el valle?", ["Huesos secos que revivieron",
     "Un ejército", "Un bosque", "Un barco"], 0, "Ezequiel 37:1-10"),
   p("¿Qué corazón prometió Dios dar?", ["Un corazón nuevo",
     "Un corazón de piedra", "Ningún corazón", "Un corazón de oro"],
     0, "Ezequiel 36:26"),
   p("¿Qué salía del templo en la visión?", ["Un río que sanaba",
     "Humo", "Fuego", "Viento"], 0, "Ezequiel 47:1"),
 ], [
   {"a": "Ezequiel", "b": "El centinela"},
   {"a": "El valle", "b": "Los huesos secos"},
   {"a": "El río Quebar", "b": "El destierro"},
   {"a": "El templo", "b": "El río que sana"},
 ]),
 "regreso": ([
   p("¿Qué rey dejó volver al pueblo a Jerusalén?",
     ["Ciro", "Faraón", "Herodes", "Saúl"], 0, "Esdras 1:1-2"),
   p("¿Qué hizo Nehemías al saber que el muro estaba caído?",
     ["Lloró y oró", "Se rió", "Se fue", "Escribió un libro"],
     0, "Nehemías 1:4"),
   p("¿En cuántos días terminaron el muro?",
     ["Cincuenta y dos", "Siete", "Cien", "Mil"], 0, "Nehemías 6:15"),
   p("¿Qué profeta animó al pueblo a seguir construyendo?",
     ["Hageo", "Jonás", "Elías", "Daniel"], 0, "Hageo 1:8"),
 ], [
   {"a": "Ciro", "b": "El permiso para volver"},
   {"a": "Esdras", "b": "La ley"}, {"a": "Nehemías", "b": "El muro"},
   {"a": "Hageo", "b": "El ánimo para seguir"},
 ]),
 "job": ([
   p("¿Qué hizo Job cuando lo perdió todo?",
     ["Siguió confiando en Dios", "Se escondió", "Se fue lejos", "Dejó de hablar"],
     0, "Job 1:21"),
   p("¿Desde dónde le habló Dios a Job?", ["Desde la tormenta", "Desde el mar",
     "Desde una nube", "Desde el templo"], 0, "Job 38:1"),
   p("¿Qué recibió Job al final?", ["El doble de lo que tenía", "Una corona",
     "Un barco", "Nada"], 0, "Job 42:10"),
   p("¿Dónde empieza la sabiduría, según Proverbios?",
     ["En el respeto a Dios", "En la escuela", "En el dinero", "En los años"],
     0, "Proverbios 1:7"),
 ], [
   {"a": "Job", "b": "La paciencia"}, {"a": "Los amigos", "b": "Las palabras de más"},
   {"a": "Proverbios", "b": "La sabiduría"},
   {"a": "Eclesiastés", "b": "Todo tiene su tiempo"},
 ]),
 "salmos": ([
   p("¿Cómo empieza el salmo 23?", ["El Señor es mi pastor",
     "Alaben al Señor", "Dios es mi luz", "Cantad al Señor"], 0, "Salmo 23:1"),
   p("¿A qué compara el salmo 119 la palabra de Dios?",
     ["A una lámpara", "A un río", "A una montaña", "A un árbol"],
     0, "Salmo 119:105"),
   p("¿Qué pidió David en el salmo 51?", ["Un corazón limpio", "Oro",
     "Un trono", "Un ejército"], 0, "Salmo 51:10"),
   p("¿Cómo termina el libro de los Salmos?",
     ["Que todo lo que respira alabe a Dios", "Con una guerra", "Con un viaje",
      "Con una carta"], 0, "Salmo 150:6"),
 ], [
   {"a": "Salmo 23", "b": "El pastor"}, {"a": "Salmo 119", "b": "La lámpara"},
   {"a": "Salmo 51", "b": "El corazón limpio"},
   {"a": "Salmo 150", "b": "La alabanza"},
 ]),
 "cartas": ([
   p("¿Qué dijo Pablo que no puede separarnos de Dios?",
     ["Nada", "El mar", "La noche", "El invierno"], 0, "Romanos 8:38-39"),
   p("¿Qué es lo más grande, según 1 Corintios 13?",
     ["El amor", "La fuerza", "El oro", "La fama"], 0, "1 Corintios 13:13"),
   p("¿De qué habló Pablo en Efesios 6?", ["De la armadura de Dios",
     "De un barco", "De una casa", "De un camino"], 0, "Efesios 6:11"),
   p("¿Qué escribió Juan sobre Dios?", ["Dios es amor", "Dios está lejos",
     "Dios duerme", "Dios se fue"], 0, "1 Juan 4:8"),
 ], [
   {"a": "Romanos", "b": "Nada nos separa"},
   {"a": "1 Corintios", "b": "El amor"},
   {"a": "Efesios", "b": "La armadura"},
   {"a": "Santiago", "b": "La fe en acción"},
 ]),
}


def main() -> None:
    mapa = json.loads(MAPA.read_text(encoding="utf-8"))
    for z in mapa["zonas"]:
        if z["id"] in CONTENIDO:
            preguntas, parejas = CONTENIDO[z["id"]]
            z["preguntas"] = preguntas
            z["parejas"] = parejas
    MAPA.write_text(json.dumps(mapa, ensure_ascii=False, indent=1) + "\n",
                    encoding="utf-8")
    flojos = [(z["id"], len(z["preguntas"]), len(z["parejas"]))
              for z in mapa["zonas"]
              if len(z.get("preguntas", [])) < 3 or len(z.get("parejas", [])) < 4]
    print("mundos sin suficiente contenido:", flojos or "ninguno")


if __name__ == "__main__":
    main()
