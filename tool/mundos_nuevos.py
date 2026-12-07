"""Mete los 14 mundos nuevos en mapa.json y arma el plano de Jerusalén.

Las paradas salen de tool/caminos/paradas.json, que las ubicó sobre el camino
dibujado en cada imagen. Acá va el contenido: títulos, resúmenes y el juego
de los chicos, más el alfiler de cada mundo en el mapa que le toca.

Se corre una sola vez; después todo se edita en mapa.json.
"""

import json
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
MAPA = RAIZ / "contenido/recursos/assets/mapa/mapa.json"
PARADAS = Path(__file__).parent / "caminos/paradas.json"

A = "animales"
C = "comida"
O = "objetos"


def elegir(pedido, correctos, otros):
    return {"tipo": "elegir", "pedido": pedido,
            "correctos": correctos, "otros": otros}


def atrapar(pedido, fondo="#2C3E7A"):
    return {"tipo": "atrapar", "pedido": pedido,
            "buenos": ["premios/estrella"], "malos": ["obstaculos/piedra"],
            "fondo": fondo}


# (titulo, libro, capitulo, resumen, juego de chicos)
MUNDOS = {
 "jacob": ("Isaac y Jacob", "Génesis 25-36", [
   ("Nacen Esaú y Jacob", "GEN", 25,
    "Isaac y Rebeca tuvieron dos hijos mellizos muy distintos: Esaú, que era cazador, y Jacob, que se quedaba en las tiendas.",
    elegir("¡Toca los animales del campo!", [f"{A}/ciervo", f"{A}/conejo", f"{A}/zorro"],
           [f"{C}/pan", f"{O}/lampara", f"{C}/cantaro"])),
   ("El plato de lentejas", "GEN", 25,
    "Esaú volvió del campo con mucha hambre y le cambió a Jacob su derecho de hijo mayor por un plato de comida.",
    elegir("¡Toca lo que se come!", [f"{C}/pan", f"{C}/higo", f"{C}/uvas", f"{C}/granada"],
           [f"{O}/lampara", f"{O}/arpa", f"{O}/trompeta"])),
   ("La bendición del padre", "GEN", 27,
    "Jacob se hizo pasar por su hermano para recibir la bendición de su padre Isaac, que ya estaba viejo y no veía.",
    atrapar("¡Atrapa las estrellas!", "#5B4A2E")),
   ("La escalera de Betel", "GEN", 28,
    "Jacob durmió con una piedra por almohada y soñó con una escalera que llegaba al cielo. Dios le prometió acompañarlo.",
    atrapar("¡Atrapa las estrellas del sueño!")),
   ("Jacob y Raquel", "GEN", 29,
    "Jacob llegó a un pozo, conoció a Raquel y trabajó muchos años para poder casarse con ella.",
    elegir("¡Toca los animales del rebaño!", [f"{A}/oveja", f"{A}/carnero", f"{A}/vaca", f"{A}/burro"],
           [f"{A}/leon", f"{A}/serpiente", f"{A}/cuervo"])),
   ("La lucha junto al río", "GEN", 32,
    "Jacob luchó toda la noche junto al río y recibió un nombre nuevo: Israel.",
    atrapar("¡Atrapa las estrellas de la noche!")),
 ]),
 "jose": ("José en Egipto", "Génesis 37-50", [
   ("La túnica de colores", "GEN", 37,
    "Jacob le regaló a José una túnica preciosa, y sus hermanos se pusieron celosos.",
    elegir("¡Toca la ropa y las cosas de vestir!", [f"{O}/tunica"],
           [f"{C}/pan", f"{O}/lampara", f"{O}/cantaro" if False else f"{C}/cantaro"])),
   ("Vendido por sus hermanos", "GEN", 37,
    "Sus hermanos lo tiraron a un pozo seco y después lo vendieron a unos mercaderes que iban a Egipto.",
    elegir("¡Toca los animales que cruzan el desierto!", [f"{A}/camello", f"{A}/camella", f"{A}/burro"],
           [f"{A}/pez-azul" if False else f"{A}/tortuga", f"{A}/oso", f"{A}/ciervo"])),
   ("Los sueños en la cárcel", "GEN", 40,
    "En la cárcel, José explicó los sueños de dos servidores del faraón, porque Dios le daba entendimiento.",
    atrapar("¡Atrapa las estrellas de los sueños!")),
   ("Las vacas del faraón", "GEN", 41,
    "El faraón soñó con siete vacas gordas y siete flacas. José le dijo que venían siete años buenos y siete de hambre.",
    elegir("¡Toca las vacas!", [f"{A}/vaca", f"{A}/toro"],
           [f"{A}/oveja", f"{A}/camello", f"{A}/leon", f"{A}/paloma"])),
   ("Los graneros de Egipto", "GEN", 41,
    "José guardó comida durante los años buenos, y cuando llegó el hambre hubo pan para todos.",
    elegir("¡Toca la comida guardada!", [f"{C}/pan", f"{C}/datiles", f"{C}/higo", f"{C}/uvas"],
           [f"{O}/arpa", f"{O}/honda", f"{O}/trompeta"])),
   ("El perdón a sus hermanos", "GEN", 45,
    "José perdonó a sus hermanos y los abrazó. Dios había usado todo aquello para salvar a su familia.",
    atrapar("¡Atrapa las estrellas del reencuentro!", "#3B6E4A")),
 ]),
 "tabernaculo": ("El tabernáculo", "Éxodo 25-40", [
   ("Una ofrenda de corazón", "EXO", 25,
    "Dios pidió una ofrenda a quien quisiera darla de corazón, para construir un lugar santo en medio del campamento.",
    elegir("¡Toca lo que sirve para construir!", [f"{O}/tablas", f"{C}/cantaro"],
           [f"{A}/leon", f"{A}/conejo", f"{C}/manzana"])),
   ("El arca del pacto", "EXO", 25,
    "Hicieron un arca de madera cubierta de oro para guardar las tablas de la ley.",
    elegir("¡Toca el arca y las tablas!", [f"{O}/arca", f"{O}/tablas"],
           [f"{O}/arpa", f"{C}/pan", f"{A}/oveja", f"{O}/honda"])),
   ("El candelabro de oro", "EXO", 25,
    "El candelabro de oro alumbraba el lugar santo y nunca se apagaba.",
    elegir("¡Toca lo que da luz!", [f"{O}/lampara"],
           [f"{C}/pan", f"{A}/oveja", f"{O}/trompeta", f"{C}/uvas"])),
   ("El patio y el altar", "EXO", 27,
    "Alrededor del tabernáculo pusieron cortinas blancas, y adentro el altar donde se ofrecían los sacrificios.",
    atrapar("¡Atrapa las estrellas sobre el patio!", "#8A6A42")),
   ("Las ropas del sacerdote", "EXO", 28,
    "Aarón recibió ropas especiales para servir a Dios, con piedras preciosas con los nombres de las doce tribus.",
    elegir("¡Toca la ropa!", [f"{O}/tunica"],
           [f"{C}/pan", f"{O}/arpa", f"{A}/paloma", f"{O}/pozo"])),
   ("La gloria llena el lugar", "EXO", 40,
    "Cuando todo estuvo terminado, una nube cubrió el tabernáculo y la gloria de Dios lo llenó.",
    atrapar("¡Atrapa las estrellas de la nube!")),
 ]),
 "moab": ("Las llanuras de Moab", "Deuteronomio", [
   ("Moisés recuerda el camino", "DEU", 1,
    "Antes de entrar a la tierra prometida, Moisés le recordó al pueblo todo lo que Dios había hecho por ellos.",
    atrapar("¡Atrapa las estrellas del desierto!", "#7A5B3A")),
   ("Los mandamientos otra vez", "DEU", 5,
    "Moisés repitió los diez mandamientos para que los hijos también los conocieran.",
    elegir("¡Toca las tablas de la ley!", [f"{O}/tablas"],
           [f"{O}/arpa", f"{C}/pan", f"{A}/oveja", f"{O}/honda"])),
   ("Escucha, Israel", "DEU", 6,
    "Amarás a Dios con todo tu corazón. Moisés dijo que estas palabras se enseñaran en casa, de día y de noche.",
    atrapar("¡Atrapa las estrellas!")),
   ("Bendición o maldición", "DEU", 28,
    "Moisés puso delante del pueblo dos caminos: obedecer a Dios y vivir bien, o alejarse y sufrir.",
    elegir("¡Toca los frutos buenos de la tierra!", [f"{C}/uvas", f"{C}/higo", f"{C}/granada", f"{C}/olivo"],
           [f"{A}/serpiente", f"{A}/cuervo", f"{A}/leon"])),
   ("Josué toma el relevo", "DEU", 31,
    "Moisés le pasó el mando a Josué y le dijo: esfuérzate y sé valiente, Dios va contigo.",
    atrapar("¡Atrapa las estrellas del valor!")),
   ("Moisés mira la tierra", "DEU", 34,
    "Desde lo alto del monte Nebo, Moisés vio la tierra prometida antes de morir.",
    atrapar("¡Atrapa las estrellas desde el monte!", "#4A6E8A")),
 ]),
 "samuel": ("Samuel y Saúl", "1 Samuel 1-15", [
   ("Ana pide un hijo", "1SA", 1,
    "Ana lloró en el santuario pidiendo un hijo, y prometió dedicarlo a Dios. Así nació Samuel.",
    atrapar("¡Atrapa las estrellas de la oración!")),
   ("Dios llama a Samuel", "1SA", 3,
    "De noche, Samuel oyó una voz que lo llamaba. Al fin respondió: habla, que tu siervo escucha.",
    elegir("¡Toca lo que alumbra de noche!", [f"{O}/lampara"],
           [f"{C}/pan", f"{A}/oveja", f"{O}/arpa", f"{C}/uvas"])),
   ("El arca es llevada", "1SA", 4,
    "Los filisteos ganaron la batalla y se llevaron el arca de Dios. Fue un día muy triste para Israel.",
    elegir("¡Toca el arca!", [f"{O}/arca"],
           [f"{O}/tablas", f"{O}/trompeta", f"{C}/cantaro", f"{A}/burro"])),
   ("El pueblo pide un rey", "1SA", 8,
    "El pueblo quiso un rey como el de los otros pueblos, aunque Dios ya era su Rey.",
    atrapar("¡Atrapa las estrellas!", "#5B6E3A")),
   ("Saúl es ungido rey", "1SA", 10,
    "Samuel derramó aceite sobre la cabeza de Saúl y lo presentó como el primer rey de Israel.",
    elegir("¡Toca lo que suena en la fiesta!", [f"{O}/trompeta", f"{O}/arpa"],
           [f"{C}/pan", f"{A}/oveja", f"{O}/pozo", f"{C}/higo"])),
   ("Saúl desobedece", "1SA", 15,
    "Saúl no hizo lo que Dios le mandó. Samuel le dijo que obedecer vale más que cualquier ofrenda.",
    atrapar("¡Atrapa las estrellas!", "#6E4A3A")),
 ]),
 "salomon": ("Salomón y el templo", "1 Reyes 1-11", [
   ("Salomón pide sabiduría", "1KI", 3,
    "Dios le dijo a Salomón que pidiera lo que quisiera, y él pidió sabiduría para gobernar bien.",
    atrapar("¡Atrapa las estrellas de la sabiduría!")),
   ("Las dos madres", "1KI", 3,
    "Dos mujeres reclamaban al mismo bebé. Salomón descubrió quién era la verdadera madre.",
    atrapar("¡Atrapa las estrellas!", "#4A5B8A")),
   ("Piedra y cedro", "1KI", 5,
    "Trajeron piedras enormes y troncos de cedro del Líbano para levantar la casa de Dios.",
    elegir("¡Toca lo que sirve para construir!", [f"{O}/tablas"],
           [f"{C}/pan", f"{A}/paloma", f"{O}/arpa", f"{C}/uvas"])),
   ("Se levanta el templo", "1KI", 6,
    "El templo tardó siete años. Era de piedra por fuera y estaba cubierto de oro por dentro.",
    atrapar("¡Atrapa las estrellas sobre el templo!", "#8A7A42")),
   ("La oración de Salomón", "1KI", 8,
    "Cuando el templo estuvo listo, Salomón oró pidiendo que Dios escuchara a todo el que viniera allí.",
    elegir("¡Toca lo que se usa para alabar!", [f"{O}/arpa", f"{O}/trompeta"],
           [f"{O}/honda", f"{C}/pan", f"{A}/burro", f"{C}/cantaro"])),
   ("La reina de Sabá", "1KI", 10,
    "Una reina vino de muy lejos para conocer la sabiduría de Salomón, y se quedó admirada.",
    elegir("¡Toca los regalos que trajo!", [f"{C}/granada", f"{C}/datiles", f"{C}/uvas"],
           [f"{A}/serpiente", f"{O}/honda", f"{A}/cuervo"])),
 ]),
 "reino-dividido": ("El reino dividido", "1 Reyes 12-16", [
   ("Roboam no escucha", "1KI", 12,
    "El pueblo le pidió a Roboam que aliviara las cargas, pero él escuchó a los jóvenes y respondió con dureza.",
    atrapar("¡Atrapa las estrellas!", "#6E4A4A")),
   ("El reino se parte en dos", "1KI", 12,
    "Diez tribus se fueron con Jeroboam al norte y dos quedaron con Roboam al sur. Israel quedó partido.",
    atrapar("¡Atrapa las estrellas!", "#5B3A5B")),
   ("Los becerros de oro", "1KI", 12,
    "Jeroboam hizo dos becerros de oro para que la gente no fuera a Jerusalén, y el pueblo se apartó de Dios.",
    elegir("¡Toca los animales de verdad, no los de oro!", [f"{A}/oveja", f"{A}/burro", f"{A}/paloma"],
           [f"{O}/arca", f"{O}/tablas", f"{O}/trompeta"])),
   ("Reyes que no escucharon", "1KI", 15,
    "Uno tras otro, muchos reyes del norte hicieron lo malo y llevaron al pueblo por mal camino.",
    atrapar("¡Atrapa las estrellas!", "#4A4A5B")),
   ("Josafat busca a Dios", "2CH", 17,
    "En el sur hubo reyes buenos. Josafat mandó maestros por todas las ciudades para enseñar la ley.",
    elegir("¡Toca lo que se usa para enseñar!", [f"{O}/tablas", f"{O}/lampara"],
           [f"{O}/honda", f"{A}/leon", f"{C}/uvas", f"{A}/cuervo"])),
   ("Samaria cae", "2KI", 17,
    "El reino del norte fue llevado cautivo porque no quiso escuchar a Dios ni a sus profetas.",
    atrapar("¡Atrapa las estrellas!", "#3A3A4A")),
 ]),
 "isaias": ("Isaías y Ezequías", "Isaías; 2 Reyes 18-20", [
   ("La visión del templo", "ISA", 6,
    "Isaías vio a Dios en su trono y dijo: aquí estoy, envíame a mí.",
    atrapar("¡Atrapa las estrellas del templo!", "#8A6A2E")),
   ("La señal de Emanuel", "ISA", 7,
    "Isaías anunció que una joven tendría un hijo y lo llamarían Emanuel, que significa Dios con nosotros.",
    atrapar("¡Atrapa las estrellas de la promesa!")),
   ("Un niño nos es nacido", "ISA", 9,
    "El profeta habló de un niño que iba a nacer y sería Príncipe de paz.",
    elegir("¡Toca lo que trae paz!", [f"{A}/paloma", f"{A}/oveja", f"{A}/paloma-volando"],
           [f"{O}/honda", f"{A}/leon", f"{A}/serpiente"])),
   ("El rey enemigo amenaza", "2KI", 18,
    "El rey de Asiria rodeó Jerusalén y se burló, diciendo que ningún dios podría salvarla.",
    atrapar("¡Atrapa las estrellas!", "#4A4A3A")),
   ("La oración de Ezequías", "2KI", 19,
    "Ezequías llevó la carta del enemigo al templo y la extendió delante de Dios. Dios salvó la ciudad.",
    elegir("¡Toca lo que hay en el templo!", [f"{O}/lampara", f"{O}/arca"],
           [f"{O}/honda", f"{A}/camello", f"{C}/uvas", f"{A}/zorro"])),
   ("La sombra vuelve atrás", "2KI", 20,
    "Ezequías se enfermó y Dios le dio quince años más de vida, con la señal de la sombra que retrocedió.",
    atrapar("¡Atrapa las estrellas de la señal!")),
 ]),
 "jeremias": ("Jeremías", "Jeremías; Lamentaciones", [
   ("Dios llama a Jeremías", "JER", 1,
    "Jeremías dijo que era muy joven para hablar, y Dios le respondió que no tuviera miedo porque estaría con él.",
    atrapar("¡Atrapa las estrellas!", "#5B5B4A")),
   ("La casa del alfarero", "JER", 18,
    "Dios mandó a Jeremías a ver a un alfarero: cuando una vasija salía mal, él la volvía a formar.",
    elegir("¡Toca las vasijas de barro!", [f"{C}/cantaro"],
           [f"{O}/arpa", f"{A}/oveja", f"{O}/tablas", f"{C}/pan"])),
   ("La vasija rota", "JER", 19,
    "Jeremías rompió una vasija delante de todos para mostrar lo que pasaría si el pueblo no cambiaba.",
    atrapar("¡Atrapa las estrellas!", "#6E5B4A")),
   ("Jeremías en la cisterna", "JER", 38,
    "Lo bajaron con sogas a una cisterna de barro por decir la verdad, y un hombre bueno lo rescató.",
    elegir("¡Toca lo que saca agua!", [f"{O}/pozo", f"{C}/cantaro"],
           [f"{O}/arpa", f"{A}/paloma", f"{C}/pan", f"{O}/honda"])),
   ("Cae Jerusalén", "JER", 39,
    "La ciudad fue tomada y el templo destruido. El pueblo fue llevado lejos, a Babilonia.",
    atrapar("¡Atrapa las estrellas en la noche triste!", "#2E2E3A")),
   ("Nuevas cada mañana", "LAM", 3,
    "En medio de la tristeza, Jeremías escribió que el amor de Dios es nuevo cada mañana.",
    atrapar("¡Atrapa las estrellas del amanecer!", "#8A6A5B")),
 ]),
 "ezequiel": ("Ezequiel", "Ezequiel", [
   ("Junto al río Quebar", "EZE", 1,
    "Lejos de su tierra, Ezequiel vio la gloria de Dios junto a un río de Babilonia.",
    atrapar("¡Atrapa las estrellas junto al río!", "#3A5B6E")),
   ("El centinela", "EZE", 3,
    "Dios puso a Ezequiel como vigía: tenía que avisarle al pueblo, como el que cuida una ciudad.",
    atrapar("¡Atrapa las estrellas de la vigilia!")),
   ("Un corazón nuevo", "EZE", 36,
    "Dios prometió quitar el corazón de piedra y poner un corazón que sepa querer.",
    elegir("¡Toca lo que está vivo!", [f"{A}/paloma", f"{C}/brote", f"{A}/oveja"],
           [f"{O}/tablas", f"{O}/honda", f"{C}/cantaro"])),
   ("El valle de los huesos", "EZE", 37,
    "Ezequiel vio un valle lleno de huesos secos que volvieron a tener vida cuando Dios sopló sobre ellos.",
    atrapar("¡Atrapa las estrellas sobre el valle!", "#5B5B5B")),
   ("El templo medido", "EZE", 40,
    "En una visión, Ezequiel recorrió un templo nuevo mientras un hombre lo iba midiendo.",
    atrapar("¡Atrapa las estrellas del templo!", "#6E6E7A")),
   ("El río que sana", "EZE", 47,
    "Del templo salía un río que iba creciendo, y donde llegaba todo revivía.",
    elegir("¡Toca lo que crece junto al agua!", [f"{C}/brote", f"{C}/olivo", f"{O}/palmera"],
           [f"{O}/honda", f"{A}/cuervo", f"{O}/trompeta"])),
 ]),
 "regreso": ("El regreso", "Esdras; Nehemías", [
   ("El decreto de Ciro", "EZR", 1,
    "El rey Ciro dejó volver al pueblo a Jerusalén para reconstruir la casa de Dios.",
    atrapar("¡Atrapa las estrellas de la buena noticia!")),
   ("El camino de vuelta", "EZR", 2,
    "Miles de familias emprendieron el largo viaje de regreso con todo lo que podían llevar.",
    elegir("¡Toca los animales que cargan el equipaje!", [f"{A}/burro", f"{A}/camello", f"{A}/caballo"],
           [f"{A}/pez-naranja" if False else f"{A}/tortuga", f"{A}/mariposa", f"{A}/abeja"])),
   ("Los cimientos del templo", "EZR", 3,
    "Cuando pusieron los cimientos, unos gritaban de alegría y otros lloraban acordándose del templo viejo.",
    atrapar("¡Atrapa las estrellas!", "#7A6A4A")),
   ("Hageo anima al pueblo", "HAG", 1,
    "La obra se había parado. El profeta Hageo les dijo que era tiempo de volver a levantar la casa de Dios.",
    elegir("¡Toca las herramientas y materiales!", [f"{O}/tablas", f"{C}/cantaro"],
           [f"{O}/arpa", f"{A}/oveja", f"{C}/uvas", f"{A}/paloma"])),
   ("Nehemías oye la noticia", "NEH", 1,
    "Nehemías supo que el muro de Jerusalén estaba caído y lloró, y después oró y pidió permiso al rey.",
    atrapar("¡Atrapa las estrellas de la oración!")),
   ("El muro terminado", "NEH", 6,
    "El muro se terminó en cincuenta y dos días, trabajando todos juntos.",
    atrapar("¡Atrapa las estrellas sobre el muro!", "#5B6E4A")),
 ]),
 "job": ("Job y los sabios", "Job; Proverbios", [
   ("Job lo pierde todo", "JOB", 1,
    "Job era un hombre bueno que lo perdió todo en un solo día, y aun así no dejó de confiar en Dios.",
    elegir("¡Toca los animales del campo de Job!", [f"{A}/oveja", f"{A}/camello", f"{A}/vaca", f"{A}/burro"],
           [f"{A}/leon", f"{A}/serpiente", f"{A}/cuervo"])),
   ("Los amigos que hablan de más", "JOB", 4,
    "Tres amigos vinieron a acompañarlo, pero empezaron a decirle cosas que no eran ciertas.",
    atrapar("¡Atrapa las estrellas!", "#4A4A4A")),
   ("¿Dónde estabas tú?", "JOB", 38,
    "Dios le habló a Job desde la tormenta y le mostró lo grande que es todo lo que Él hizo.",
    atrapar("¡Atrapa las estrellas en la tormenta!", "#2E3A4A")),
   ("Dios le devuelve el doble", "JOB", 42,
    "Al final Job recibió el doble de lo que tenía, y vivió muchos años más.",
    elegir("¡Toca los frutos de la cosecha!", [f"{C}/uvas", f"{C}/higo", f"{C}/granada", f"{C}/datiles"],
           [f"{O}/honda", f"{A}/serpiente", f"{O}/trompeta"])),
   ("El principio de la sabiduría", "PRO", 1,
    "Los proverbios enseñan que el respeto a Dios es donde empieza todo el buen entendimiento.",
    atrapar("¡Atrapa las estrellas de la sabiduría!")),
   ("Todo tiene su tiempo", "ECC", 3,
    "Hay tiempo de reír y tiempo de llorar, tiempo de sembrar y tiempo de recoger.",
    elegir("¡Toca lo que crece en su tiempo!", [f"{C}/brote", f"{C}/olivo", f"{C}/uvas"],
           [f"{O}/arca", f"{O}/trompeta", f"{A}/leon"])),
 ]),
 "salmos": ("Los salmos", "Salmos", [
   ("El Señor es mi pastor", "PSA", 23,
    "El salmo más conocido dice que Dios cuida como un pastor cuida a sus ovejas.",
    elegir("¡Toca las ovejas del rebaño!", [f"{A}/oveja", f"{A}/carnero"],
           [f"{A}/leon", f"{A}/zorro", f"{A}/serpiente", f"{A}/cuervo"])),
   ("Los cielos cuentan", "PSA", 19,
    "El cielo y las estrellas hablan de lo grande que es Dios, sin decir una sola palabra.",
    atrapar("¡Atrapa las estrellas del cielo!")),
   ("Un corazón limpio", "PSA", 51,
    "David pidió perdón y le rogó a Dios que le diera un corazón limpio y un espíritu nuevo.",
    atrapar("¡Atrapa las estrellas del perdón!", "#4A5B7A")),
   ("Canten al Señor", "PSA", 100,
    "Este salmo invita a entrar por sus puertas con alegría y a cantarle con todo el corazón.",
    elegir("¡Toca los instrumentos!", [f"{O}/arpa", f"{O}/trompeta"],
           [f"{C}/pan", f"{A}/oveja", f"{O}/pozo", f"{C}/uvas"])),
   ("Lámpara a mis pies", "PSA", 119,
    "La palabra de Dios alumbra el camino como una lámpara en la oscuridad.",
    elegir("¡Toca lo que alumbra!", [f"{O}/lampara"],
           [f"{C}/pan", f"{O}/honda", f"{A}/burro", f"{C}/cantaro"])),
   ("Alabe todo lo que respira", "PSA", 150,
    "El último salmo llama a todos, con todos los instrumentos, a alabar a Dios.",
    atrapar("¡Atrapa las estrellas de la alabanza!", "#7A5B8A")),
 ]),
 "cartas": ("Las cartas", "Romanos a Judas", [
   ("Nada nos separa", "ROM", 8,
    "Pablo escribió que nada en el mundo puede separarnos del amor de Dios.",
    atrapar("¡Atrapa las estrellas!")),
   ("El himno al amor", "1CO", 13,
    "El amor es paciente, es bondadoso, y todo lo soporta. Sin amor, nada sirve.",
    elegir("¡Toca lo que habla de paz!", [f"{A}/paloma", f"{A}/paloma-volando"],
           [f"{O}/honda", f"{A}/leon", f"{A}/serpiente", f"{A}/cuervo"])),
   ("La armadura de Dios", "EPH", 6,
    "Pablo habló de una armadura: la verdad, la fe y la paz para estar firmes.",
    atrapar("¡Atrapa las estrellas del escudo!", "#4A5B6E")),
   ("Siempre alegres", "PHI", 4,
    "Desde la cárcel, Pablo escribió que estuvieran siempre alegres y no se preocuparan por nada.",
    atrapar("¡Atrapa las estrellas de la alegría!", "#6E8A4A")),
   ("La fe en acción", "JAM", 2,
    "Santiago escribió que la fe se nota en lo que uno hace, no solo en lo que dice.",
    elegir("¡Toca lo que se comparte con el que necesita!", [f"{C}/pan", f"{O}/tunica", f"{C}/cantaro"],
           [f"{O}/honda", f"{A}/serpiente", f"{O}/trompeta"])),
   ("Dios es amor", "1JO", 4,
    "Juan lo dijo con tres palabras: Dios es amor. Y quien ama, conoce a Dios.",
    atrapar("¡Atrapa las estrellas del amor!", "#8A4A6E")),
 ]),
}

# Alfiler de cada mundo nuevo: en qué mapa y dónde.
PINES = {
 "jacob": ("canaan", 0.455, 0.405, "Betel", "right"),
 "jose": ("general", 0.4150, 0.5560, "Egipto (José)", "left"),
 "tabernaculo": ("general", 0.4760, 0.6360, "El tabernáculo", "left"),
 "moab": ("canaan", 0.760, 0.470, "Moab", "left"),
 "samuel": ("canaan", 0.545, 0.300, "Siloh", "right"),
 "reino-dividido": ("canaan", 0.400, 0.255, "Samaria", "left"),
 "ezequiel": ("general", 0.7430, 0.4760, "Río Quebar", "right"),
 "job": ("general", 0.6560, 0.6480, "Uz", "right"),
 "cartas": ("general", 0.5020, 0.3330, "Las cartas", "left"),
 # Los de Jerusalén van en su propio plano.
 "salomon": ("jerusalen", 0.650, 0.125, "El templo", "left"),
 "isaias": ("jerusalen", 0.660, 0.600, "El estanque", "left"),
 "jeremias": ("jerusalen", 0.205, 0.745, "La muralla", "right"),
 "regreso": ("jerusalen", 0.620, 0.820, "La puerta nueva", "left"),
 "salmos": ("jerusalen", 0.420, 0.470, "Las gradas", "right"),
}

# Los tres que ya existían y también son Jerusalén: se mudan al plano.
MUDAN = {
 "david": (0.225, 0.420, "Ciudad de David", "right"),
 "pascua": (0.135, 0.105, "La cruz y la tumba", "right"),
 "iglesia": (0.385, 0.655, "Pentecostés", "right"),
}

ORDEN = [
 "eden", "caida", "diluvio", "babel", "abraham", "jacob", "jose", "egipto",
 "sinai", "tabernaculo", "desierto", "moab", "jerico", "jueces", "samuel",
 "david", "salomon", "reino-dividido", "elias", "isaias", "jeremias",
 "ezequiel", "profetas", "regreso", "job", "salmos", "belen", "galilea",
 "pascua", "iglesia", "pablo", "cartas", "apocalipsis",
]


def main() -> None:
    mapa = json.loads(MAPA.read_text(encoding="utf-8"))
    puntos = json.loads(PARADAS.read_text(encoding="utf-8"))
    por_id = {z["id"]: z for z in mapa["zonas"]}

    for zid, (nombre, referencia, paradas) in MUNDOS.items():
        xy = puntos[zid]
        mapaz, px, py, etiqueta, lado = PINES[zid]
        por_id[zid] = {
            "id": zid,
            "nombre": nombre,
            "referencia": referencia,
            "imagen": f"assets/mapa/zonas/{zid}.webp",
            "ancho": 1438,
            "alto": 2576,
            "paradas": [
                {"titulo": t, "libro": lib, "capitulo": cap, "resumen": res,
                 "x": xy[i][0], "y": xy[i][1], "ninos": juego}
                for i, (t, lib, cap, res, juego) in enumerate(paradas)
            ],
            "general": {"mapa": mapaz, "x": px, "y": py,
                        "etiqueta": etiqueta, "lado": lado},
            "preguntas": [],
            "parejas": [],
        }

    # Los tres de Jerusalén que ya existían cambian de mapa, no de contenido.
    for zid, (px, py, etiqueta, lado) in MUDAN.items():
        por_id[zid]["general"] = {"mapa": "jerusalen", "x": px, "y": py,
                                  "etiqueta": etiqueta, "lado": lado}

    mapa["zonas"] = [por_id[z] for z in ORDEN]

    # El plano de Jerusalén: un acercamiento más, como Canaán.
    mapa["mapas"]["jerusalen"] = {
        "imagen": "assets/mapa/jerusalen.webp",
        "ancho": 1438,
        "alto": 2576,
        "rotulos": [
            {"texto": "Monte del Templo", "x": 0.66, "y": 0.06},
            {"texto": "Ciudad de David", "x": 0.24, "y": 0.50},
            {"texto": "Monte de los Olivos", "x": 0.86, "y": 0.40},
            {"texto": "Valle de Cedrón", "x": 0.70, "y": 0.95},
        ],
    }
    # Y la puerta que lo abre, desde Canaán.
    canaan = mapa["mapas"]["canaan"]
    canaan.setdefault("regiones", [])
    if not any(r["id"] == "jerusalen" for r in canaan["regiones"]):
        canaan["regiones"].append({
            "id": "jerusalen", "etiqueta": "Jerusalén",
            "x": 0.385, "y": 0.492, "lado": "right", "abre": "jerusalen",
            "zonas": ["david", "salomon", "isaias", "jeremias", "regreso",
                      "salmos", "pascua", "iglesia"],
        })
    # Canaán ya no muestra sueltos a los que se mudaron.
    region_canaan = next(r for r in mapa["mapas"]["general"]["regiones"]
                         if r["id"] == "canaan")
    region_canaan["zonas"] = [z for z in ORDEN
                              if por_id[z]["general"]["mapa"] == "canaan"]

    MAPA.write_text(json.dumps(mapa, ensure_ascii=False, indent=1) + "\n",
                    encoding="utf-8")
    print(f"mundos: {len(mapa['zonas'])}")
    print("paradas:", sum(len(z["paradas"]) for z in mapa["zonas"]))
    print("zone_ids:", json.dumps(ORDEN))
    print("zone_stops:", json.dumps([len(por_id[z]["paradas"]) for z in ORDEN]))


if __name__ == "__main__":
    main()
