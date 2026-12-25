"""Pistas del crucigrama, una por palabra.

Las palabras son las escritas a mano en sopa.palabras (las conocidas). Las que
salen de la Biblia por frecuencia (grupos «biblia*») no entran: son buenas para
buscar letras en una sopa, pero nadie puede adivinar «Jedutún» con una pista.

Cada pista es corta, dice algo que la gente puede saber, y no nombra la palabra
que hay que adivinar. Se comprueban con `python3 tool/pistas_crucigrama.py`.
"""

import json
import os
import re
import sys
import unicodedata

AQUI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
JUEGOS = os.path.join(AQUI, 'contenido/recursos/assets/juegos/juegos.json')
BIBLIA = os.path.join(AQUI, 'contenido/recursos/assets/biblia/spabll')

PISTAS = {
    # personajes
    'ADÁN': 'El primer hombre',
    'EVA': 'La primera mujer',
    'CAÍN': 'Mató a su propio hermano en el campo',
    'ABEL': 'Pastor de ovejas, segundo hijo de Adán',
    'SET': 'Hijo de Adán nacido después de la muerte de Abel',
    'ENOC': 'Caminó con Dios y Dios se lo llevó',
    'MATUSALÉN': 'El hombre que más años vivió',
    'NOÉ': 'Construyó el arca por orden de Dios',
    'SEM': 'Hijo mayor de Noé',
    'CAM': 'Hijo de Noé, padre de Canaán',
    'JAFET': 'Hijo menor de Noé',
    'ABRAHAM': 'Salió de su tierra y fue padre de muchas naciones',
    'SARA': 'Se rió cuando le dijeron que iba a tener un hijo',
    'AGAR': 'Sierva egipcia que huyó al desierto',
    'ISMAEL': 'Hijo de Abraham y de la sierva egipcia',
    'ISAAC': 'Hijo prometido a Abraham y Sara',
    'REBECA': 'Dio de beber a los camellos junto al pozo',
    'ESAÚ': 'Cambió su primogenitura por un plato de comida',
    'JACOB': 'Luchó toda la noche y le cambiaron el nombre',
    'RAQUEL': 'Esposa amada de Jacob, madre de José',
    'LEA': 'Primera esposa de Jacob',
    'RUBÉN': 'Hijo mayor de Jacob',
    'SIMEÓN': 'Hijo de Jacob, hermano de Leví',
    'LEVÍ': 'Hijo de Jacob del que vienen los sacerdotes',
    'BENJAMÍN': 'El menor de los hijos de Jacob',
    'JOSÉ': 'Vendido por sus hermanos, llegó a gobernar Egipto',
    'EFRAÍN': 'Hijo menor de José, bendecido con la derecha',
    'LOT': 'Sobrino de Abraham que escapó de Sodoma',
    'MOISÉS': 'Sacó al pueblo de Egipto y abrió el mar',
    'AARÓN': 'Hermano de Moisés y primer sumo sacerdote',
    'MIRIAM': 'Hermana de Moisés que cantó junto al mar',
    'JOSUÉ': 'Sucedió a Moisés y derribó los muros de Jericó',
    'CALEB': 'Espía que confió en Dios junto con Josué',
    'RAHAB': 'Escondió a los espías en Jericó',
    'DÉBORA': 'Jueza y profetisa que juzgaba bajo una palmera',
    'GEDEÓN': 'Venció a Madián con solo trescientos hombres',
    'SANSÓN': 'Su fuerza se iba si le cortaban el cabello',
    'RUT': 'Moabita que no quiso dejar a su suegra',
    'NOEMÍ': 'Volvió de Moab amargada y sin hijos',
    'BOOZ': 'Dueño del campo que se casó con la moabita',
    'ELÍ': 'Sacerdote de Silo que crió a Samuel',
    'SAMUEL': 'Oyó la voz de Dios siendo niño en el templo',
    'GOLIAT': 'Gigante filisteo vencido por una piedra',
    'JONATÁN': 'Hijo de Saúl y amigo fiel de David',
    'ABIGAÍL': 'Mujer prudente que salió al encuentro de David',
    'NATÁN': 'Profeta que le contó a David la historia de la oveja',
    'ELÍAS': 'Se lo llevó un carro de fuego al cielo',
    'ELISEO': 'Pidió doble porción del espíritu de su maestro',
    'NAAMÁN': 'Se lavó siete veces en el Jordán y sanó',
    'JONÁS': 'Lo tragó un gran pez por huir de Dios',
    'DANIEL': 'Pasó la noche entre leones sin un rasguño',
    'SADRAC': 'Uno de los tres jóvenes del horno de fuego',
    'MESAC': 'Compañero de Sadrac y Abednego en el horno',
    'ABEDNEGO': 'Salió del horno sin olor a quemado',
    'ESTER': 'Reina que arriesgó su vida por su pueblo',
    'MARDOQUEO': 'No se inclinaba ante Amán',
    'NEHEMÍAS': 'Reconstruyó la muralla de Jerusalén',
    'ESDRAS': 'Escriba que leyó la ley al pueblo',
    'JOB': 'Lo perdió todo y siguió bendiciendo a Dios',
    'ISAÍAS': 'Profeta que vio al Señor en un trono alto',
    'JEREMÍAS': 'Profeta que lloró por Jerusalén',
    'EZEQUIEL': 'Vio un valle lleno de huesos secos',
    'OSEAS': 'Profeta a quien Dios mandó amar a una infiel',
    'JOEL': 'Profeta de la plaga de langostas',
    'AMÓS': 'Pastor y cultivador de higos hecho profeta',
    'ABDÍAS': 'Profeta del libro más corto del Antiguo Testamento',
    'MIQUEAS': 'Anunció que el Mesías nacería en Belén',
    'NAHÚM': 'Profetizó contra Nínive',
    'HABACUC': 'Profeta que le reclamó a Dios y esperó respuesta',
    'SOFONÍAS': 'Profeta del día del Señor',
    'HAGEO': 'Animó al pueblo a reconstruir el templo',
    'ZACARÍAS': 'Profeta de las visiones nocturnas',
    'MALAQUÍAS': 'Último profeta del Antiguo Testamento',
    'MARÍA': 'Un ángel le dijo que iba a tener un hijo',
    'ISABEL': 'Su hijo saltó en su vientre al oír el saludo',
    'ANA': 'Oró llorando en el templo y le nació Samuel',
    'JESÚS': 'Nació en Belén y murió por todos',
    'LÁZARO': 'Salió de la tumba después de cuatro días',
    'MARTA': 'Se afanaba sirviendo mientras su hermana escuchaba',
    'ZAQUEO': 'Se subió a un árbol porque era de baja estatura',
    'NICODEMO': 'Fue a ver a Jesús de noche',
    'BARTIMEO': 'Ciego de Jericó que gritó y recibió la vista',
    'ESTEBAN': 'Primero en morir por causa del evangelio',
    'BERNABÉ': 'Compañero de viaje de Pablo, llamado hijo de consolación',
    'TIMOTEO': 'Joven a quien Pablo llamaba su hijo en la fe',
    'SILAS': 'Cantaba con Pablo en la cárcel de Filipos',
    'LIDIA': 'Vendedora de púrpura que abrió su casa',
    'PRISCILA': 'Hacía tiendas junto a su esposo y a Pablo',
    'AQUILA': 'Esposo de Priscila, compañero de oficio de Pablo',
    'TITO': 'Pablo lo dejó en Creta y le escribió una carta',
    'FILEMÓN': 'Pablo le escribió pidiendo por su siervo',
    # reyes
    'SAÚL': 'Primer rey de Israel, más alto que todos',
    'DAVID': 'Pastor, músico y rey; mató al gigante',
    'SALOMÓN': 'Pidió sabiduría y construyó el templo',
    'ROBOAM': 'En sus días el reino se partió en dos',
    'JEROBOAM': 'Primer rey del reino del norte',
    'ABÍAS': 'Rey de Judá, hijo de Roboam',
    'JOSAFAT': 'Rey de Judá que mandó cantores al frente',
    'ACAB': 'Rey de Israel casado con Jezabel',
    'JEZABEL': 'Reina que persiguió a los profetas',
    'JEHÚ': 'Conducía su carro con furia',
    'JOÁS': 'Coronado rey a los siete años',
    'AMASÍAS': 'Rey de Judá, hijo de Joás',
    'UZÍAS': 'Rey de Judá que murió leproso por su soberbia',
    'JOTAM': 'Rey de Judá, hijo de Uzías',
    'ACAZ': 'Rey de Judá que cerró el templo',
    'EZEQUÍAS': 'Rey enfermo a quien Dios le dio quince años más',
    'JOSÍAS': 'Rey niño en cuyos días se halló el libro de la ley',
    'SEDEQUÍAS': 'Último rey de Judá antes del destierro',
    'OMRÍ': 'Rey de Israel que compró el monte de Samaria',
    'FARAÓN': 'Así se llamaba al rey de Egipto',
    'HERODES': 'Rey que mandó matar a los niños de Belén',
    'CIRO': 'Rey persa que dejó volver a los judíos',
    'DARÍO': 'Rey que mandó a Daniel al foso de los leones',
    'ASUERO': 'Rey persa que hizo reina a Ester',
    'ARTAJERJES': 'Rey persa que dejó ir a Nehemías',
    'BELSASAR': 'Vio una mano escribiendo en la pared',
    # discípulos
    'PEDRO': 'Negó a Jesús tres veces antes del canto del gallo',
    'ANDRÉS': 'Hermano de Pedro, también pescador',
    'SANTIAGO': 'Hijo de Zebedeo, hermano de Juan',
    'JUAN': 'El discípulo a quien Jesús amaba',
    'FELIPE': 'Apóstol que le dijo a Natanael «ven y ve»',
    'BARTOLOMÉ': 'Uno de los doce apóstoles',
    'MATEO': 'Cobrador de impuestos que dejó todo y siguió a Jesús',
    'TOMÁS': 'No creyó hasta meter el dedo en la herida',
    'TADEO': 'Apóstol también llamado Judas, no el traidor',
    'SIMÓN': 'Apóstol al que llamaban el celote',
    'JUDAS': 'Entregó a Jesús por treinta monedas de plata',
    'MATÍAS': 'Fue elegido para ocupar el lugar del traidor',
    'PABLO': 'Perseguía a la iglesia hasta que lo cegó una luz',
    # ciudades
    'JERUSALÉN': 'La ciudad del templo',
    'BELÉN': 'Allí nació Jesús',
    'NAZARET': 'Pueblo donde Jesús creció',
    'JERICÓ': 'Sus muros cayeron al séptimo día',
    'HEBRÓN': 'Allí está la cueva que compró Abraham',
    'SILO': 'Allí estuvo el tabernáculo antes del templo',
    'SIQUEM': 'Allí enterraron los huesos de José',
    'SAMARIA': 'Capital del reino del norte',
    'CAFARNAÚM': 'Ciudad junto al lago donde Jesús enseñaba',
    'BETANIA': 'Pueblo de Marta, María y Lázaro',
    'EMAÚS': 'Camino donde dos lo reconocieron al partir el pan',
    'CANÁ': 'Allí el agua se volvió vino',
    'BETEL': 'Allí Jacob soñó con una escalera al cielo',
    'GABAÓN': 'Allí el sol se detuvo en el cielo',
    'BERSEBÁ': 'Pozo del juramento, al sur de Canaán',
    'HARÁN': 'Allí vivió Labán, tío de Jacob',
    'LAQUIS': 'Ciudad fortificada de Judá',
    'JOPE': 'Puerto donde Jonás se embarcó huyendo',
    'SUSA': 'Palacio donde vivió la reina Ester',
    'DAMASCO': 'Camino donde Pablo quedó ciego',
    'ANTIOQUÍA': 'Allí los llamaron cristianos por primera vez',
    'ÉFESO': 'Ciudad del templo de Diana',
    'CORINTO': 'Pablo le escribió dos cartas',
    'FILIPOS': 'Allí un terremoto abrió la cárcel de Pablo',
    'TESALÓNICA': 'Pablo le escribió dos cartas',
    'ROMA': 'Capital del imperio; allí llegó Pablo preso',
    'ATENAS': 'Allí Pablo habló del dios no conocido',
    'NÍNIVE': 'Se arrepintió con la predicación de Jonás',
    'BABILONIA': 'Allí llevaron cautivo al pueblo de Judá',
    'SODOMA': 'Cayó fuego del cielo sobre ella',
    'GOMORRA': 'Ciudad destruida junto con Sodoma',
    'GAZA': 'Allí Sansón derribó las columnas',
    'TIRO': 'Ciudad de comerciantes junto al mar',
    'SIDÓN': 'Ciudad vecina de Tiro',
    'CESAREA': 'Allí Pedro entró en casa de Cornelio',
    'TARSO': 'Ciudad donde nació Pablo',
    'DERBE': 'Ciudad que Pablo visitó en su viaje',
    'LISTRA': 'Allí sanó un cojo y los tomaron por dioses',
    'ICONIO': 'Ciudad que Pablo y Bernabé recorrieron',
    'MILETO': 'Allí Pablo se despidió de los ancianos de Éfeso',
    'PATMOS': 'Isla donde Juan recibió el Apocalipsis',
    # países y regiones
    'EGIPTO': 'Tierra de las diez plagas',
    'CANAÁN': 'La tierra prometida',
    'ISRAEL': 'Nombre nuevo de Jacob y de su pueblo',
    'MOAB': 'Tierra de donde vino Rut',
    'EDOM': 'Tierra de los descendientes de Esaú',
    'AMÓN': 'Pueblo vecino de Moab, al otro lado del Jordán',
    'SIRIA': 'De allí era Naamán, el leproso',
    'ASIRIA': 'Imperio que se llevó cautivo al reino del norte',
    'PERSIA': 'Imperio de Ciro y de Ester',
    'GRECIA': 'Tierra de Atenas y Corinto',
    'GALILEA': 'Región del lago donde Jesús llamó a los pescadores',
    'JUDEA': 'Región de Jerusalén y Belén',
    'MACEDONIA': 'Un hombre llamó a Pablo en sueños desde allí',
    'ARABIA': 'Desierto al que fue Pablo tras su conversión',
    'ETIOPÍA': 'De allí era el eunuco que leía a Isaías',
    'MEDIA': 'Reino unido al de Persia en tiempos de Daniel',
    'CALDEA': 'Tierra de Ur, de donde salió Abraham',
    'FENICIA': 'Costa de Tiro y Sidón',
    'FILISTEA': 'Tierra de los enemigos de Sansón y David',
    'MADIÁN': 'Allí Moisés cuidó ovejas cuarenta años',
    'AMALEC': 'Pueblo que atacó a Israel al salir de Egipto',
    'BASÁN': 'Región famosa por sus toros y encinas',
    'GALACIA': 'Pablo les escribió una carta',
    'ACAYA': 'Región de Corinto, en Grecia',
    'CHIPRE': 'Isla de donde era Bernabé',
    'CRETA': 'Isla donde Pablo dejó a Tito',
    'ITALIA': 'País al que llevaron a Pablo para ver al César',
    # ángeles
    'GABRIEL': 'Ángel que anunció el nacimiento de Jesús',
    'MIGUEL': 'Arcángel que pelea contra el dragón',
    'SERAFÍN': 'Ser de seis alas que clama «santo, santo, santo»',
    'QUERUBÍN': 'Ser alado que guardaba el camino al árbol de la vida',
    # libros
    'GÉNESIS': 'Primer libro de la Biblia',
    'ÉXODO': 'Libro de la salida de Egipto',
    'LEVÍTICO': 'Libro de las leyes de los sacerdotes',
    'NÚMEROS': 'Libro del censo y los cuarenta años en el desierto',
    'JUECES': 'Libro de Gedeón, Débora y Sansón',
    'CRÓNICAS': 'Libro doble que repasa la historia de los reyes',
    'SALMOS': 'Libro de cánticos y oraciones',
    'PROVERBIOS': 'Libro de dichos sabios de Salomón',
    'ECLESIASTÉS': 'Libro que dice que todo es vanidad',
    'HECHOS': 'Libro del comienzo de la iglesia',
    'ROMANOS': 'Carta más larga de Pablo',
    'GÁLATAS': 'Carta de Pablo sobre la libertad en Cristo',
    'EFESIOS': 'Carta de Pablo sobre la armadura de Dios',
    'FILIPENSES': 'Carta del gozo, escrita desde la cárcel',
    'COLOSENSES': 'Carta de Pablo sobre la supremacía de Cristo',
    'HEBREOS': 'Carta de la galería de los héroes de la fe',
    'APOCALIPSIS': 'Último libro de la Biblia',
    # montes, ríos y lugares
    'SINAÍ': 'Monte donde Dios dio los diez mandamientos',
    'HOREB': 'Monte de la zarza que ardía sin consumirse',
    'CARMELO': 'Monte donde Elías desafió a los profetas de Baal',
    'NEBO': 'Monte desde donde Moisés vio la tierra prometida',
    'ARARAT': 'Allí se detuvo el arca de Noé',
    'SIÓN': 'Monte de la ciudad de David',
    'MORIA': 'Monte donde Abraham iba a ofrecer a su hijo',
    'OLIVOS': 'Monte desde el cual Jesús subió al cielo',
    'GETSEMANÍ': 'Huerto donde Jesús oró sudando sangre',
    'GÓLGOTA': 'Lugar de la calavera, donde crucificaron a Jesús',
    'EDÉN': 'Huerto del principio, con el árbol de la vida',
    'JORDÁN': 'Río donde Jesús fue bautizado',
    'NILO': 'Río de Egipto donde pusieron a Moisés en una cesta',
    'ÉUFRATES': 'Río grande que salía del Edén',
    'TIGRIS': 'Río de Mesopotamia, hermano del Éufrates',
    'CEDRÓN': 'Arroyo que Jesús cruzó camino al huerto',
    'HERMÓN': 'Monte nevado del norte de Israel',
    'TABOR': 'Monte donde Débora reunió al ejército',
    'GILBOA': 'Monte donde murió el rey Saúl',
    'MEGUIDO': 'Llanura de batallas, al pie del Carmelo',
    'PENIEL': 'Allí Jacob dijo haber visto a Dios cara a cara',
    'MAMRÉ': 'Encinar donde Abraham recibió a los tres visitantes',
    'SILOÉ': 'Estanque donde el ciego se lavó y vio',
    # nombres que están en más de un grupo
    'JUDÁ': 'Hijo de Jacob; también el reino del sur',
    'MANASÉS': 'Hijo mayor de José; también un rey de Judá',
    'ASA': 'Rey de Judá que quitó los ídolos de la tierra',
}


def pelar(p):
    return ''.join(c for c in unicodedata.normalize('NFD', p)
                   if unicodedata.category(c) != 'Mn')


def amano(juegos):
    """Las palabras escritas a mano: las que llevan pista."""
    palabras = []
    for grupo, lista in juegos['sopa']['palabras'].items():
        if grupo.startswith('biblia'):
            continue
        palabras += lista
    return palabras


def enlabiblia():
    """Todas las palabras que aparecen en el texto, para comprobar."""
    hay = set()
    corta = re.compile(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]+")
    for f in sorted(os.listdir(BIBLIA)):
        if not f.endswith('.json'):
            continue
        with open(os.path.join(BIBLIA, f), encoding='utf-8') as fh:
            d = json.load(fh)
        if not isinstance(d, dict) or 'capitulos' not in d:
            continue
        for cap in d['capitulos']:
            for v in cap:
                t = v[1] if isinstance(v, list) and len(v) > 1 else ''
                if isinstance(t, str):
                    for m in corta.finditer(t):
                        hay.add(pelar(m.group(0)).upper())
    return hay


CORTA = re.compile(r"[A-Za-zÁÉÍÓÚÑáéíóúñ]+")


def cargar():
    """Todos los versículos en memoria, una sola vez."""
    with open(os.path.join(BIBLIA, 'libros.json'), encoding='utf-8') as fh:
        indice = json.load(fh)
    texto = []
    for libro in indice:
        archivo = os.path.join(BIBLIA, libro['id'] + '.json')
        if not os.path.exists(archivo):
            continue
        with open(archivo, encoding='utf-8') as fh:
            d = json.load(fh)
        for ncap, cap in enumerate(d['capitulos'], 1):
            for v in cap:
                if not (isinstance(v, list) and len(v) > 1):
                    continue
                t = v[1]
                if isinstance(t, str) and 40 <= len(t) <= 170:
                    texto.append((f"{libro['abrev']} {ncap}:{v[0]}", t))
    return texto


def buscar(palabra, texto, solo_nombre):
    """El versículo más corto donde aparece la palabra, con ella tapada.

    Va guardado junto a la pista porque el juego corre en el teléfono y no
    puede buscar en la Biblia entera.

    Con solo_nombre, el texto tiene que traerla en mayúscula: si no, «Rut»
    cae en «ruta» y «Media» en «media hora». Se vuelve a probar sin eso solo
    para las que nunca van en mayúscula, como «serafines».
    """
    buscada = pelar(palabra).upper()
    mejor = None
    for cita, t in texto:
        if mejor is not None and len(t) >= len(mejor[1]):
            continue
        for m in CORTA.finditer(t):
            crudo = m.group(0)
            if solo_nombre and not crudo[0].isupper():
                continue
            w = pelar(crudo).upper()
            # Exacta, o en plural: en esta versión «serafín» solo aparece
            # como «serafines». Nada de otros finales, o «Rut» pesca «ruta».
            if w != buscada and w not in (buscada + 'S', buscada + 'ES'):
                continue
            mejor = (cita, t[:m.start()] + '_____' + t[m.end():])
            break
    if mejor is None:
        return None
    return {'cita': mejor[0], 'texto': mejor[1]}


def versiculo(palabra, texto):
    return (buscar(palabra, texto, True)
            or buscar(palabra, texto, False))


def main():
    with open(JUEGOS, encoding='utf-8') as fh:
        juegos = json.load(fh)
    palabras = amano(juegos)

    faltan = [p for p in palabras if p not in PISTAS]
    sobran = [p for p in PISTAS if p not in palabras]
    mal = []
    for p, pista in PISTAS.items():
        # La pista no puede nombrar la palabra que hay que adivinar.
        if pelar(p).upper() in pelar(pista).upper():
            mal.append(p)

    hay = enlabiblia()
    nohay = [p for p in palabras if pelar(p).upper() not in hay]

    print(f'palabras con pista  : {len(palabras) - len(faltan)} de {len(palabras)}')
    if faltan:
        print('  SIN PISTA        :', ', '.join(faltan))
    if sobran:
        print('  pista de más     :', ', '.join(sobran))
    if mal:
        print('  la pista se delata:', ', '.join(mal))
    if nohay:
        print('  no están en el texto:', ', '.join(nohay))
    if faltan or sobran or mal:
        return 1

    texto = cargar()
    versiculos, sinversiculo = {}, []
    for pal in palabras:
        v = versiculo(pal, texto)
        if v:
            versiculos[pal] = v
        else:
            sinversiculo.append(pal)
    print(f'con versículo de ayuda: {len(versiculos)} de {len(palabras)}')
    if sinversiculo:
        print('  sin versículo    :', ', '.join(sinversiculo))

    cruci = juegos.setdefault('crucigrama', {})
    cruci['pistas'] = {p: PISTAS[p] for p in palabras}
    cruci['versiculos'] = versiculos
    with open(JUEGOS, 'w', encoding='utf-8') as fh:
        json.dump(juegos, fh, ensure_ascii=False, indent=2)
        fh.write('\n')
    print('escritas en juegos.json, en crucigrama.pistas')
    return 0


if __name__ == '__main__':
    sys.exit(main())
