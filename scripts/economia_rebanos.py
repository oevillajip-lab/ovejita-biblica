"""Economía de rebaños: cuánto tarda un rebaño en subir de rango (perlas) y de
título (semillas). Uso: python scripts/economia_rebanos.py

Fórmula: umbral_k = ritmo_ref · días_k, donde ritmo_ref es lo que junta por
día el rebaño de referencia (20 miembros con la mezcla «típica») y días_k el
tiempo que queremos que le cueste llegar al rango k. Además cada rango pide
un mínimo de miembros activos (jugaron en los últimos 14 días), así un rebaño
chico no llega arriba aunque juegue mucho.
"""

# Por miembro y por día de calendario (promedio, ya contando los días que no juega).
JUGADOR = {
    #            perlas (desafíos ganados)   semillas (Biblia + reto del día + retos)
    'muy activo': (5.0, 380),   # ~4 capítulos + reto del día, casi al tope del mes
    'constante': (2.5, 240),    # ~2 capítulos + reto del día
    'regular': (1.0, 115),      # ~1 capítulo, reto del día 6 de cada 10 días
    'ocasional': (0.25, 40),    # medio capítulo, 4 días por semana
}

REBANOS = {
    'Fuerte (20: 6 muy activos, 8 constantes, 6 regulares)':
        {'muy activo': 6, 'constante': 8, 'regular': 6},
    'Típico (20: 2 muy activos, 4 constantes, 8 regulares, 6 ocasionales)':
        {'muy activo': 2, 'constante': 4, 'regular': 8, 'ocasional': 6},
    'Mediano (12: 1 muy activo, 3 constantes, 5 regulares, 3 ocasionales)':
        {'muy activo': 1, 'constante': 3, 'regular': 5, 'ocasional': 3},
    'Chico de elite (5 muy activos)': {'muy activo': 5},
}

RANGOS = [  # (nombre, perlas, miembros activos)
    ('Redil', 0, 0), ('Aprisco', 1_000, 5), ('Pradera', 5_000, 10),
    ('Valle', 15_000, 15), ('Monte Sion', 35_000, 20),
]
TITULOS = [  # (nombre, semillas de siempre, miembros activos)
    ('Sembradores', 0, 0), ('Cultivadores', 100_000, 5), ('Cosechadores', 500_000, 10),
    ('Sabios', 1_500_000, 15), ('Fieles', 3_500_000, 20),
]


def ritmo(mezcla, i):
    return sum(JUGADOR[t][i] * n for t, n in mezcla.items())


def tiempo(dias):
    if dias is None:
        return 'nunca (faltan miembros)'
    if dias < 60:
        return f'{dias:.0f} días'
    if dias < 730:
        return f'{dias / 30.4:.1f} meses'
    return f'{dias / 365:.1f} años'


for nombre, mezcla in REBANOS.items():
    miembros = sum(mezcla.values())
    print(f'\n{nombre}: {ritmo(mezcla, 0):.1f} perlas/día, {ritmo(mezcla, 1):,.0f} semillas/día')
    for titulo, lista, i in (('Rangos (perlas)', RANGOS, 0), ('Títulos (semillas)', TITULOS, 1)):
        print(f'  {titulo}:')
        for n, umbral, minimo in lista[1:]:
            dias = None if miembros < minimo else umbral / ritmo(mezcla, i)
            print(f'    {n:<13} {umbral:>10,}  ({minimo} activos)  {tiempo(dias)}')
