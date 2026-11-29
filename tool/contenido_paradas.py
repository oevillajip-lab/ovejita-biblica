"""Contenido de los juegos de cada parada del mapa.

Escribe en app/assets/mapa/mapa.json, para cada parada:
  - "resumen": una frase que cuenta lo que pasa (se muestra antes del juego).
  - "ninos": el juego para niños (elegir, atrapar o carrera).
y para cada zona:
  - "preguntas": preguntas para jóvenes y adultos.
  - "parejas": pares para "unir con flecha".
El juego de jóvenes y adultos de cada parada se elige en la app (trivia, unir
u ordenar los hechos de la zona).

Uso: python3 tool/contenido_paradas.py
"""
import json
from pathlib import Path

MAPA = Path(__file__).resolve().parent.parent / "app" / "assets" / "mapa" / "mapa.json"

BIRDS = ["animales/paloma", "animales/codorniz", "animales/cuervo", "animales/gorrion"]
ANIMALS = ["animales/oso", "animales/conejo", "animales/caballo", "animales/zorro", "animales/tortuga", "animales/ardilla", "animales/burro", "animales/vaca"]
FRUITS = ["comida/manzana", "comida/uvas", "comida/granada", "comida/higo", "comida/datiles"]
FISH = ["mar/pez-naranja", "mar/pez-azul", "mar/pez-amarillo", "mar/pez-verde", "mar/pez-rosado", "mar/pez-plateado"]
OBJS = ["objetos/arpa", "objetos/trompeta", "objetos/honda", "objetos/tablas", "objetos/lampara", "objetos/pesebre", "objetos/tunica", "objetos/pozo", "objetos/palmera", "objetos/regalos-sabios"]


def elegir(pedido, correctos, otros):
    return {"tipo": "elegir", "pedido": pedido, "correctos": correctos, "otros": otros}


def atrapar(pedido, buenos, malos=None, fondo="#BFE6F7"):
    return {"tipo": "atrapar", "pedido": pedido, "buenos": buenos, "malos": malos or ["obstaculos/piedra"], "fondo": fondo}


def carrera(pedido, fondo, obstaculos, premios=None):
    return {"tipo": "carrera", "pedido": pedido, "fondo": f"assets/juegos/fondos/carrera-{fondo}.webp",
            "obstaculos": obstaculos, "premios": premios or ["premios/espigas", "premios/moneda"]}


def objs_except(*ex):
    return [o for o in OBJS if o not in ex]


STARS = ["premios/estrella"]
HEARTS = ["premios/corazon", "premios/estrella"]

ZONAS = {
    "eden": {
        "paradas": [
            ("Al principio todo estaba oscuro. Dios dijo: «¡Que haya luz!», y hubo luz.", atrapar("¡Atrapa las estrellas de luz!", STARS, fondo="#2C3E7A")),
            ("Dios separó el cielo de las aguas.", atrapar("¡Junta las gotas de agua!", ["premios/gota"])),
            ("Dios hizo la tierra seca y la llenó de plantas y árboles con fruta.", atrapar("¡Atrapa las frutas!", FRUITS[:4])),
            ("Dios puso el sol para el día, y la luna y las estrellas para la noche.", elegir("Toca las estrellas", ["premios/estrella", "objetos/estrella-belen"], ["premios/corazon", "premios/gota", "comida/manzana", "premios/moneda"])),
            ("Dios llenó el mar de peces, el cielo de aves y la tierra de animales.", elegir("¿Quién vive en el agua? Toca los peces", ["mar/pez-naranja", "mar/pez-azul"], ANIMALS[:5])),
            ("Dios formó a Adán y a Eva y los puso a cuidar el jardín del Edén.", carrera("¡Corre por el jardín y junta espigas!", "eden", ["obstaculos/piedra", "obstaculos/tronco", "obstaculos/arbusto-espinas"])),
        ],
        "preguntas": [
            ("¿Qué creó Dios el primer día?", ["La luz", "Los animales", "Los peces", "Las personas"], 0, "Génesis 1:3-5"),
            ("¿En cuántos días creó Dios todo?", ["Tres", "Seis, y el séptimo descansó", "Diez", "Cuarenta"], 1, "Génesis 2:2"),
            ("¿Cómo se llamaba el jardín donde Dios puso a Adán?", ["Getsemaní", "Edén", "Canaán", "Sinaí"], 1, "Génesis 2:8"),
            ("¿De qué formó Dios a Adán?", ["Del agua", "Del polvo de la tierra", "De una roca", "De una nube"], 1, "Génesis 2:7"),
            ("¿Qué trabajo le dio Dios a Adán en el jardín?", ["Construir una ciudad", "Cuidar y cultivar el jardín", "Pescar", "Cuidar ovejas"], 1, "Génesis 2:15"),
            ("¿Qué hizo Dios el séptimo día?", ["Creó el mar", "Descansó", "Creó las aves", "Creó la luna"], 1, "Génesis 2:2-3"),
        ],
        "parejas": [("Día 1", "La luz"), ("Día 2", "El cielo"), ("Día 3", "Las plantas"), ("Día 4", "El sol y la luna"), ("Día 6", "Los animales y las personas")],
    },
    "diluvio": {
        "paradas": [
            ("Dios le pidió a Noé que construyera un arca, y Noé obedeció.", carrera("¡Corre a ayudar a Noé!", "eden", ["obstaculos/tronco", "obstaculos/piedra", "obstaculos/cerca"])),
            ("Noé y su familia trabajaron mucho construyendo el arca de madera.", atrapar("¡Junta la madera para el arca!", ["obstaculos/tronco", "obstaculos/rama"], ["obstaculos/piedra"])),
            ("Los animales entraron al arca de dos en dos: macho y hembra.", elegir("¡Sube a los leones al arca!", ["animales/leon", "animales/leona"], ["animales/oso", "animales/jirafa", "animales/caballo", "animales/oveja"])),
            ("Llovió cuarenta días y cuarenta noches, y el arca flotaba sobre el agua.", elegir("¡Rápido, que suban los elefantes!", ["animales/elefante", "animales/elefanta"], ["animales/camello", "animales/vaca", "animales/osa", "animales/conejo"])),
            ("Noé soltó una paloma y volvió con una ramita de olivo: ¡la tierra se secaba!", elegir("Toca la paloma con la ramita", ["animales/paloma-volando"], ["animales/cuervo", "animales/gorrion", "animales/codorniz", "animales/mariposa"])),
            ("Dios puso el arco iris en el cielo como señal de su promesa.", atrapar("¡Junta los corazones de la promesa!", HEARTS)),
        ],
        "preguntas": [
            ("¿Cuántos días llovió durante el diluvio?", ["7", "12", "40", "100"], 2, "Génesis 7:12"),
            ("¿Cómo entraron los animales al arca?", ["De a uno", "De dos en dos", "De a diez", "Todos juntos sin orden"], 1, "Génesis 7:9"),
            ("¿Qué ave volvió con una hoja de olivo?", ["Un cuervo", "Una paloma", "Un águila", "Un gorrión"], 1, "Génesis 8:11"),
            ("¿Sobre qué montes se detuvo el arca?", ["Sinaí", "Carmelo", "Ararat", "Sion"], 2, "Génesis 8:4"),
            ("¿Qué señal puso Dios como promesa de no volver a destruir la tierra con agua?", ["Una estrella", "El arco iris", "Una nube", "Un trueno"], 1, "Génesis 9:13"),
            ("¿De qué madera mandó Dios hacer el arca?", ["Cedro", "Madera resinosa (gofer)", "Olivo", "Roble"], 1, "Génesis 6:14"),
        ],
        "parejas": [("Noé", "Construyó el arca"), ("La paloma", "Trajo una hoja de olivo"), ("El cuervo", "Salió y no volvió"), ("El arco iris", "Señal de la promesa"), ("Ararat", "Donde se detuvo el arca")],
    },
    "abraham": {
        "paradas": [
            ("Dios le dijo a Abraham que dejara su tierra y fuera a donde Él le mostraría.", carrera("¡Viaja con Abraham por el desierto!", "desierto", ["obstaculos/cactus", "obstaculos/piedra", "obstaculos/arbusto-espinas"])),
            ("Abraham viajó con su familia, sus ovejas y sus camellos.", elegir("Toca los camellos de Abraham", ["animales/camello", "animales/camella"], ["animales/caballo", "animales/burro", "animales/vaca", "animales/oso"])),
            ("Dios le mostró el cielo: «Tu familia será tan grande como las estrellas».", atrapar("¡Cuenta las estrellas atrapándolas!", STARS, fondo="#2C3E7A")),
            ("Abraham recibió con amor a tres visitantes y les dio de comer.", atrapar("¡Junta comida para los visitantes!", ["comida/pan", "comida/uvas", "comida/datiles", "comida/higo"])),
            ("Dios cumplió su promesa: Abraham y Sara tuvieron un hijo, Isaac.", elegir("Toca las ovejas de la familia", ["animales/oveja", "animales/carnero"], ["animales/conejo", "animales/zorro", "animales/tortuga", "animales/ardilla"])),
            ("Rebeca le dio agua al siervo de Abraham y a sus camellos.", atrapar("¡Junta agua para los camellos!", ["premios/gota", "comida/cantaro"])),
        ],
        "preguntas": [
            ("¿De qué ciudad salió Abraham?", ["Ur de los caldeos", "Egipto", "Jericó", "Babilonia"], 0, "Génesis 11:31"),
            ("¿Cómo se llamaba la esposa de Abraham?", ["Rebeca", "Sara", "Raquel", "Lea"], 1, "Génesis 17:15"),
            ("¿Qué le pidió Dios a Abraham que contara para entender su promesa?", ["La arena", "Las estrellas", "Las ovejas", "Los árboles"], 1, "Génesis 15:5"),
            ("¿Cómo se llamó el hijo de Abraham y Sara?", ["Ismael", "Isaac", "Jacob", "José"], 1, "Génesis 21:3"),
            ("¿Qué edad tenía Abraham cuando nació Isaac?", ["50", "75", "100", "120"], 2, "Génesis 21:5"),
            ("¿Dónde encontró el siervo de Abraham a Rebeca?", ["En un pozo de agua", "En el templo", "En el mercado", "En una montaña"], 0, "Génesis 24:15-16"),
        ],
        "parejas": [("Abraham", "Salió de Ur"), ("Sara", "Madre de Isaac"), ("Isaac", "Hijo de la promesa"), ("Rebeca", "Dio agua a los camellos"), ("Las estrellas", "Así de grande sería su familia")],
    },
    "egipto": {
        "paradas": [
            ("José tenía sueños que venían de Dios.", atrapar("¡Atrapa las estrellas del sueño!", STARS, fondo="#2C3E7A")),
            ("Su papá Jacob le regaló una túnica de muchos colores.", elegir("Toca la túnica de colores", ["objetos/tunica"], objs_except("objetos/tunica")[:5])),
            ("Sus hermanos lo vendieron, pero Dios estaba con José en Egipto.", carrera("¡Cruza el desierto hasta Egipto!", "desierto", ["obstaculos/cactus", "obstaculos/piedra", "obstaculos/zanja"])),
            ("José explicó los sueños del faraón: vacas gordas y vacas flacas.", elegir("Toca la vaca y el toro del sueño", ["animales/vaca", "animales/toro"], ["animales/camello", "animales/caballo", "animales/oveja", "animales/burro"])),
            ("José guardó trigo en los graneros para los años sin cosecha.", atrapar("¡Llena los graneros de trigo!", ["premios/espigas"], ["obstaculos/piedra", "obstaculos/cantaro-roto"])),
            ("José perdonó a sus hermanos y abrazó a toda su familia.", atrapar("¡Junta los corazones del perdón!", HEARTS)),
        ],
        "preguntas": [
            ("¿Qué le regaló Jacob a José?", ["Una espada", "Una túnica de colores", "Un anillo", "Un camello"], 1, "Génesis 37:3"),
            ("¿Por cuántas monedas de plata vendieron a José?", ["10", "20", "30", "40"], 1, "Génesis 37:28"),
            ("¿Qué soñó el faraón?", ["Siete vacas gordas y siete flacas", "Doce estrellas", "Una escalera", "Un río de oro"], 0, "Génesis 41:1-4"),
            ("¿Qué cargo le dio el faraón a José?", ["Soldado", "Gobernador de Egipto", "Sacerdote", "Panadero"], 1, "Génesis 41:41"),
            ("¿Por qué los hermanos de José fueron a Egipto?", ["A pasear", "A comprar alimento por el hambre", "A buscar a José", "A vender ovejas"], 1, "Génesis 42:1-3"),
            ("¿Qué hizo José cuando se dio a conocer a sus hermanos?", ["Los castigó", "Los perdonó y lloró con ellos", "Los echó", "Se escondió"], 1, "Génesis 45:1-15"),
        ],
        "parejas": [("José", "Explicaba sueños"), ("Jacob", "Regaló la túnica"), ("El faraón", "Soñó con vacas"), ("Los graneros", "Guardaban el trigo"), ("Los hermanos", "Fueron perdonados")],
    },
    "sinai": {
        "paradas": [
            ("La mamá de Moisés lo puso en una canasta en el río para salvarlo.", carrera("¡Corre por la orilla del río!", "galilea", ["obstaculos/charco", "obstaculos/piedra", "obstaculos/rama"])),
            ("Dios le habló a Moisés desde una zarza que ardía sin quemarse.", atrapar("¡Atrapa las chispas de luz!", STARS, fondo="#5A3A1E")),
            ("Dios envió señales a Egipto para que el faraón dejara ir a su pueblo.", atrapar("¡Junta estrellas y esquiva las piedras!", STARS, ["obstaculos/piedra", "obstaculos/roca"])),
            ("El pueblo salió de Egipto con sus ovejas y sus vacas.", elegir("Toca las ovejas del pueblo", ["animales/oveja", "animales/carnero"], ["animales/leon", "animales/zorro", "animales/oso", "animales/jirafa"])),
            ("Dios abrió el mar y el pueblo pasó por tierra seca.", carrera("¡Cruza el mar por tierra seca!", "desierto", ["obstaculos/ola", "obstaculos/piedra", "obstaculos/charco"])),
            ("En el desierto, Dios dio agua de una roca.", atrapar("¡Junta el agua de la roca!", ["premios/gota", "comida/cantaro"])),
            ("Dios le dio a Moisés sus mandamientos escritos en tablas de piedra.", elegir("Toca las tablas de piedra", ["objetos/tablas"], objs_except("objetos/tablas")[:5])),
        ],
        "preguntas": [
            ("¿Dónde pusieron al bebé Moisés?", ["En una cueva", "En una canasta en el río", "En un barco", "En el palacio"], 1, "Éxodo 2:3"),
            ("¿Desde dónde le habló Dios a Moisés?", ["Desde una nube", "Desde una zarza que ardía", "Desde el mar", "Desde una cueva"], 1, "Éxodo 3:2-4"),
            ("¿Cuántas plagas envió Dios sobre Egipto?", ["3", "7", "10", "12"], 2, "Éxodo 7-12"),
            ("¿Qué abrió Dios para que el pueblo escapara?", ["Una montaña", "El mar", "Un muro", "Un río de fuego"], 1, "Éxodo 14:21-22"),
            ("¿Qué salió de la roca cuando Moisés la golpeó?", ["Fuego", "Agua", "Miel", "Oro"], 1, "Éxodo 17:6"),
            ("¿En qué monte recibió Moisés los mandamientos?", ["Ararat", "Sinaí", "Carmelo", "de los Olivos"], 1, "Éxodo 19-20"),
        ],
        "parejas": [("La canasta", "Salvó al bebé Moisés"), ("La zarza", "Ardía sin quemarse"), ("El mar Rojo", "Se abrió en dos"), ("La roca", "Dio agua"), ("Las tablas", "Los mandamientos")],
    },
    "desierto": {
        "paradas": [
            ("Cada mañana Dios mandaba maná del cielo para comer.", atrapar("¡Atrapa el maná del cielo!", ["comida/mana", "premios/mana"])),
            ("Dios también mandó codornices para que el pueblo comiera.", elegir("Toca la codorniz", ["animales/codorniz"], ["animales/paloma", "animales/cuervo", "animales/gorrion", "animales/mariposa"])),
            ("Una nube de día y fuego de noche guiaban al pueblo.", carrera("¡Sigue a la nube por el desierto!", "desierto", ["obstaculos/cactus", "obstaculos/piedra", "obstaculos/arbusto-espinas"])),
            ("El pueblo armó una tienda especial para adorar a Dios: el tabernáculo.", elegir("Toca la lámpara del tabernáculo", ["objetos/lampara"], objs_except("objetos/lampara")[:5])),
            ("Doce espías exploraron Canaán y volvieron con uvas enormes.", atrapar("¡Junta las frutas de Canaán!", ["comida/uvas", "comida/granada", "comida/higo"])),
            ("Dios cuidó a su pueblo cuando miraban la serpiente de bronce.", elegir("Toca la serpiente", ["animales/serpiente"], ["animales/tortuga", "animales/zorro", "animales/conejo", "animales/ardilla"])),
        ],
        "preguntas": [
            ("¿Qué comida enviaba Dios cada mañana en el desierto?", ["Pan de trigo", "Maná", "Peces", "Frutas"], 1, "Éxodo 16:14-15"),
            ("¿Qué aves envió Dios para que el pueblo comiera carne?", ["Palomas", "Codornices", "Gallinas", "Patos"], 1, "Éxodo 16:13"),
            ("¿Qué guiaba al pueblo de día?", ["Una estrella", "Una columna de nube", "Un ángel visible", "Un río"], 1, "Éxodo 13:21"),
            ("¿Cuántos espías fueron a explorar Canaán?", ["2", "7", "12", "40"], 2, "Números 13"),
            ("¿Qué dos espías confiaron en Dios?", ["Moisés y Aarón", "Josué y Caleb", "David y Saúl", "Pedro y Juan"], 1, "Números 14:6-9"),
            ("¿Cuántos años anduvo el pueblo por el desierto?", ["7", "12", "40", "70"], 2, "Números 14:33-34"),
        ],
        "parejas": [("El maná", "Comida del cielo"), ("La nube", "Guiaba de día"), ("El tabernáculo", "Tienda para adorar"), ("Josué y Caleb", "Confiaron en Dios"), ("La serpiente de bronce", "Sanaba al mirarla")],
    },
    "jerico": {
        "paradas": [
            ("Dios le dijo a Josué: «Sé fuerte y valiente, yo estoy contigo».", carrera("¡Sé valiente y corre!", "desierto", ["obstaculos/piedra", "obstaculos/cactus", "obstaculos/roca"])),
            ("Rahab escondió a los espías en el techo de su casa.", atrapar("¡Junta las monedas y esquiva las piedras!", ["premios/moneda", "premios/monedas"])),
            ("Dios detuvo el río Jordán y el pueblo cruzó caminando.", carrera("¡Cruza el río Jordán!", "galilea", ["obstaculos/ola", "obstaculos/piedra", "obstaculos/charco"])),
            ("Durante siete días dieron vueltas a la ciudad de Jericó.", elegir("Toca la trompeta", ["objetos/trompeta"], objs_except("objetos/trompeta")[:5])),
            ("Tocaron las trompetas, gritaron, ¡y las murallas cayeron!", atrapar("¡Junta estrellas y esquiva los ladrillos!", STARS, ["obstaculos/ladrillos", "obstaculos/piedra"])),
        ],
        "preguntas": [
            ("¿Quién guió al pueblo después de Moisés?", ["Aarón", "Josué", "Caleb", "Samuel"], 1, "Josué 1:1-2"),
            ("¿Quién escondió a los espías en Jericó?", ["Débora", "Rahab", "Ester", "Rut"], 1, "Josué 2"),
            ("¿Qué río cruzó el pueblo para entrar en Canaán?", ["Nilo", "Jordán", "Éufrates", "Tigris"], 1, "Josué 3"),
            ("¿Cuántas vueltas dieron a Jericó el séptimo día?", ["1", "3", "7", "12"], 2, "Josué 6:15"),
            ("¿Qué instrumentos tocaron los sacerdotes?", ["Arpas", "Trompetas", "Tambores", "Flautas"], 1, "Josué 6:4"),
            ("¿Qué pasó con las murallas de Jericó?", ["Las quemaron", "Cayeron", "Las rompieron con martillos", "No pasó nada"], 1, "Josué 6:20"),
        ],
        "parejas": [("Josué", "Nuevo líder del pueblo"), ("Rahab", "Escondió a los espías"), ("El Jordán", "Se detuvo para cruzar"), ("Las trompetas", "Sonaron siete días"), ("Las murallas", "Cayeron al gritar")],
    },
    "david": {
        "paradas": [
            ("David cuidaba las ovejas de su papá y las protegía.", elegir("Junta las ovejas de David", ["animales/oveja", "animales/carnero"], ["animales/leon", "animales/oso", "animales/zorro", "animales/ciervo"])),
            ("Con una honda y una piedra, y confiando en Dios, David venció a Goliat.", elegir("Toca la honda de David", ["objetos/honda"], objs_except("objetos/honda")[:5])),
            ("Jonatán fue el mejor amigo de David.", atrapar("¡Junta los corazones de la amistad!", HEARTS)),
            ("David llegó a ser rey y tocaba el arpa para alabar a Dios.", elegir("Toca el arpa del rey David", ["objetos/arpa"], objs_except("objetos/arpa")[:5])),
            ("Salomón, hijo de David, construyó el templo de Dios.", atrapar("¡Junta el oro para el templo!", ["premios/moneda", "premios/monedas", "premios/estrella"])),
        ],
        "preguntas": [
            ("¿Qué trabajo tenía David de joven?", ["Pescador", "Pastor de ovejas", "Carpintero", "Soldado"], 1, "1 Samuel 16:11"),
            ("¿Con qué venció David a Goliat?", ["Con una espada", "Con una honda y una piedra", "Con un arco", "Con una lanza"], 1, "1 Samuel 17:49-50"),
            ("¿Quién era el mejor amigo de David?", ["Saúl", "Jonatán", "Absalón", "Natán"], 1, "1 Samuel 18:1-3"),
            ("¿Qué instrumento tocaba David?", ["Trompeta", "Arpa", "Tambor", "Flauta"], 1, "1 Samuel 16:23"),
            ("¿Quién construyó el templo de Jerusalén?", ["David", "Salomón", "Saúl", "Samuel"], 1, "1 Reyes 6"),
            ("¿Qué profeta ungió a David como rey?", ["Elías", "Samuel", "Isaías", "Natán"], 1, "1 Samuel 16:13"),
        ],
        "parejas": [("David", "Venció a Goliat"), ("Goliat", "El gigante filisteo"), ("Jonatán", "Amigo de David"), ("Samuel", "Ungió a David"), ("Salomón", "Construyó el templo")],
    },
    "belen": {
        "paradas": [
            ("El ángel Gabriel le dijo a María que tendría un bebé: Jesús.", atrapar("¡Atrapa la luz del ángel!", STARS, fondo="#E9DDF7")),
            ("María y José viajaron a Belén; ella iba en un burrito.", elegir("Toca el burrito de María", ["animales/burro"], ["animales/caballo", "animales/camello", "animales/vaca", "animales/oveja"])),
            ("Jesús nació en Belén y lo acostaron en un pesebre.", elegir("Toca el pesebre", ["objetos/pesebre"], objs_except("objetos/pesebre")[:5])),
            ("Los ángeles les anunciaron la buena noticia a los pastores.", elegir("Toca las ovejas de los pastores", ["animales/oveja", "animales/carnero"], ["animales/vaca", "animales/burro", "animales/camello", "animales/conejo"])),
            ("Unos sabios siguieron la estrella y le llevaron regalos a Jesús.", carrera("¡Sigue la estrella y junta estrellas!", "desierto", ["obstaculos/cactus", "obstaculos/piedra"], ["premios/estrella", "premios/moneda"])),
        ],
        "preguntas": [
            ("¿Qué ángel le anunció a María que sería la madre de Jesús?", ["Miguel", "Gabriel", "Rafael", "Uriel"], 1, "Lucas 1:26-31"),
            ("¿En qué pueblo nació Jesús?", ["Nazaret", "Belén", "Jerusalén", "Capernaúm"], 1, "Lucas 2:4-7"),
            ("¿Dónde acostaron a Jesús al nacer?", ["En una cuna", "En un pesebre", "En una cama", "En un barco"], 1, "Lucas 2:7"),
            ("¿A quiénes anunciaron primero los ángeles el nacimiento?", ["A los sacerdotes", "A los pastores", "A los reyes", "A los soldados"], 1, "Lucas 2:8-11"),
            ("¿Qué siguieron los sabios para encontrar a Jesús?", ["Un río", "Una estrella", "Un ángel", "Un mapa"], 1, "Mateo 2:9"),
            ("¿Qué regalos llevaron los sabios?", ["Pan y vino", "Oro, incienso y mirra", "Plata y telas", "Corderos"], 1, "Mateo 2:11"),
        ],
        "parejas": [("Gabriel", "Visitó a María"), ("María", "Madre de Jesús"), ("Los pastores", "Oyeron a los ángeles"), ("Los sabios", "Siguieron la estrella"), ("El pesebre", "Cuna de Jesús")],
    },
    "galilea": {
        "paradas": [
            ("Jesús invitó a Pedro y a Andrés: «Síganme».", carrera("¡Corre por la orilla con Jesús!", "galilea", ["obstaculos/piedra", "obstaculos/charco", "obstaculos/rama"])),
            ("Jesús les dijo dónde echar la red, ¡y se llenó de peces!", atrapar("¡Atrapa los peces con la red!", FISH[:5])),
            ("Jesús dijo: «¡Calma!», y el viento y las olas se calmaron.", carrera("¡Salta las olas de la tormenta!", "galilea", ["obstaculos/ola", "obstaculos/charco"])),
            ("Jesús enseñó a la gente a amar a Dios y a los demás.", atrapar("¡Junta los corazones!", HEARTS)),
            ("Con cinco panes y dos peces, Jesús alimentó a miles de personas.", elegir("Toca los panes y los peces", ["comida/panes-y-peces", "comida/pan"], ["comida/manzana", "comida/uvas", "comida/granada", "comida/higo"])),
            ("Jesús caminó sobre el agua hacia sus amigos.", atrapar("¡Junta las estrellas sobre el lago!", STARS, ["obstaculos/ola"], fondo="#1F5D8C")),
        ],
        "preguntas": [
            ("¿Qué trabajo tenían Pedro y Andrés?", ["Pastores", "Pescadores", "Carpinteros", "Cobradores"], 1, "Mateo 4:18"),
            ("¿Qué pasó cuando echaron la red donde dijo Jesús?", ["No pescaron nada", "Se llenó de peces", "Se rompió el barco", "Se fueron a dormir"], 1, "Lucas 5:6"),
            ("¿Qué hizo Jesús durante la tormenta en el lago?", ["Se escondió", "Calmó el viento y las olas", "Remó más fuerte", "Saltó al agua"], 1, "Marcos 4:39"),
            ("¿Cuántos panes y peces había para la multitud?", ["5 panes y 2 peces", "7 panes y 3 peces", "2 panes y 5 peces", "12 panes y 12 peces"], 0, "Juan 6:9"),
            ("¿Cuántas canastas sobraron?", ["2", "5", "7", "12"], 3, "Juan 6:13"),
            ("¿Qué discípulo caminó un momento sobre el agua?", ["Juan", "Pedro", "Andrés", "Tomás"], 1, "Mateo 14:29"),
        ],
        "parejas": [("Pedro y Andrés", "Pescadores"), ("La red", "Se llenó de peces"), ("La tormenta", "Jesús la calmó"), ("5 panes y 2 peces", "Alimentaron a miles"), ("Pedro", "Caminó sobre el agua")],
    },
    "pascua": {
        "paradas": [
            ("La gente recibió a Jesús en Jerusalén con ramas de palmera.", atrapar("¡Junta las ramas de palmera!", ["objetos/palmera"])),
            ("Jesús compartió el pan con sus amigos en la última cena.", elegir("Toca el pan", ["comida/pan"], ["comida/manzana", "comida/uvas", "comida/higo", "comida/granada"])),
            ("Jesús oró a su Padre en el huerto de los olivos.", elegir("Toca la rama de olivo", ["comida/olivo"], ["comida/datiles", "comida/uvas", "comida/higo", "comida/brote"])),
            ("Jesús dio su vida en la cruz por amor a nosotros.", atrapar("Junta los corazones: Jesús nos ama", ["premios/corazon"])),
            ("¡La tumba estaba vacía: Jesús resucitó!", atrapar("¡Atrapa la luz! ¡Jesús vive!", STARS, fondo="#FFF2C4")),
        ],
        "preguntas": [
            ("¿Con qué recibió la gente a Jesús en Jerusalén?", ["Con flores", "Con ramas de palmera", "Con antorchas", "Con trompetas"], 1, "Juan 12:13"),
            ("¿Qué compartió Jesús con sus discípulos en la última cena?", ["Pescado", "Pan y vino", "Frutas", "Miel"], 1, "Lucas 22:19-20"),
            ("¿Dónde oró Jesús antes de ser arrestado?", ["En el templo", "En el huerto de Getsemaní", "En Belén", "En el lago"], 1, "Mateo 26:36"),
            ("¿Qué día resucitó Jesús?", ["Al primer día", "Al tercer día", "Al séptimo día", "A los cuarenta días"], 1, "Lucas 24:7"),
            ("¿Quiénes encontraron primero la tumba vacía?", ["Los soldados", "Unas mujeres", "Los sacerdotes", "Pilato"], 1, "Lucas 24:1-3"),
            ("¿Qué gritaba la gente al recibir a Jesús?", ["¡Hosanna!", "¡Aleluya!", "¡Amén!", "¡Maranata!"], 0, "Juan 12:13"),
        ],
        "parejas": [("Las palmas", "Recibieron a Jesús"), ("La última cena", "Pan y vino"), ("Getsemaní", "Jesús oró"), ("La cruz", "Jesús dio su vida"), ("La tumba vacía", "¡Jesús resucitó!")],
    },
}


def main():
    data = json.loads(MAPA.read_text(encoding="utf-8"))
    for zone in data["zonas"]:
        content = ZONAS.get(zone["id"])
        if not content:
            continue
        stops = zone["paradas"]
        assert len(stops) == len(content["paradas"]), (zone["id"], len(stops), len(content["paradas"]))
        for stop, (resumen, ninos) in zip(stops, content["paradas"]):
            stop["resumen"] = resumen
            stop["ninos"] = ninos
        zone["preguntas"] = [dict(pregunta=q, opciones=o, correcta=c, cita=r) for q, o, c, r in content["preguntas"]]
        zone["parejas"] = [dict(a=a, b=b) for a, b in content["parejas"]]
    MAPA.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    print("listo")


if __name__ == "__main__":
    main()
