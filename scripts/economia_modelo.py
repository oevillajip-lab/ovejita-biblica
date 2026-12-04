"""Modelo de la economía de Ovi: cuánto gana cada tipo de jugador, cuánto
tarda el modo historia y qué precio y nivel lleva cada estante para que
comprarlo todo lleve 1 año (jugador constante) a 2 años (regular).
Uso: python3 scripts/economia_modelo.py  (ver docs/economia.md)."""
import math, json
# ---------- Reglas del juego (app_config, 4-dic-2026) ----------
ZONE_STOPS=[6,6,6,6,7,6,5,6,5,6,6,5,6,5,6,6,6]
STOPS=sum(ZONE_STOPS); FINALS=len(ZONE_STOPS); NORMAL=STOPS-FINALS
UNLOCK_COST=5*(FINALS-1)
GAMES_PRICES=[5,8,10,12,15,18,20,20,20,20,20]   # juegos con candado (15 juegos, 4 abiertos)
HONDA=15+30+50+80
WELCOME=10
# Perfiles: minutos/día, días activos por semana, % en rebaño, desafíos/día,
# partidas de minijuego/día, probabilidad de 3 estrellas en paradas, éxito misiones
P={
 'constante':dict(min=45,dias=7,rebano=1.0,desafios=1.0,mj=4,tres=0.6,mis=1.0,racha=1.0,lect=5),
 'regular':  dict(min=25,dias=6,rebano=0.5,desafios=0.5,mj=3,tres=0.5,mis=0.8,racha=0.25,lect=3),
 'ocasional':dict(min=15,dias=4,rebano=0.0,desafios=0.2,mj=2,tres=0.4,mis=0.5,racha=0.0,lect=1),
}
MIS_TAL=13/13          # talentos promedio por misión (13 plantillas)
MIS_LAMP=3/13          # lámparas promedio por misión
DESAFIO_TAL=5          # premio promedio
COMPET=4*25/30         # 4 competencias al mes, premio medio 25
RACHA=35/30            # 5+10+20 en una racha de 30 días
MIN_POR_PARADA=2.0     # historia + juego
EXITO=0.85             # paradas con al menos 1 estrella
def lamparas_dia(p):
    # arranca con 5; recarga 1 cada 30 min mientras juega; lectura (1 por capítulo, hasta 5);
    # misiones con lámpara. Sesiones: 1 si juega <30 min, 2 si más.
    sesiones=1 if p['min']<30 else 2
    return 5*sesiones + p['min']/30 + p['lect'] + 3*MIS_LAMP*p['mis']
def historia(p):
    plays=min(lamparas_dia(p)-p['mj'], p['min']*0.8/MIN_POR_PARADA)   # lo que queda para paradas
    nuevas=plays*EXITO
    dias_activos=STOPS/nuevas
    semanas=dias_activos/p['dias']
    tal=NORMAL*(1+p['tres'])+FINALS*(3+2*p['tres'])
    pasos=NORMAL*(20+5*(1+2*p['tres']))+FINALS*(40+10*(1+2*p['tres']))
    return dict(paradas_dia=round(nuevas,1),dias_activos=round(dias_activos),semanas=round(semanas,1),talentos=round(tal),pasos=round(pasos))
def talentos_dia(p):
    a=min(12,p['mj']*2.5)+3*MIS_TAL*p['mis']+p['desafios']*DESAFIO_TAL+p['rebano']*COMPET+p['racha']*RACHA
    return a*p['dias']/7
def pasos_dia(p):
    a=3*20*p['mis']+min(5,p['mj'])*7+60   # misiones, minijuegos, trivia/lectura
    return a*p['dias']/7
OTROS=UNLOCK_COST+sum(GAMES_PRICES)+HONDA
res={}
for k,p in P.items():
    h=historia(p); td=talentos_dia(p)
    res[k]=dict(lamparas=round(lamparas_dia(p),1),talentos_dia=round(td,1),talentos_año=round(td*365+h['talentos']+WELCOME),pasos_dia=round(pasos_dia(p)),**h)
# Presupuesto: el constante lo compra todo en 12 meses.
T=res['constante']['talentos_año']-OTROS
N=15
cum=[T*(k/N)**2 for k in range(N+1)]
def redondo(x):
    s=5 if x<100 else 10 if x<300 else 25 if x<1000 else 50
    return int(round(x/s)*s)
precios=[redondo(cum[k]-cum[k-1]) for k in range(1,N+1)]
total=sum(precios)
def nivel(s): return max(1,math.floor((1+math.sqrt(1+max(s,0)/25))/2))
reg=res['regular']
niveles=[]; acc=0
for i,pr in enumerate(precios):
    acc+=pr
    if i<2: niveles.append(1); continue
    t=acc/reg['talentos_dia']     # días hasta que el regular lo puede pagar
    s=reg['pasos']+reg['pasos_dia']*t
    niveles.append(nivel(s*0.85))  # un poco antes, para que no frene al constante
for k,r in res.items():
    r['meses_todo']=round((total+OTROS)/(r['talentos_año']/12),1)
print(json.dumps(res,indent=1,ensure_ascii=False))
print('otros gastos',OTROS,'presupuesto estantes',T,'total precios',total)
print(list(zip(range(1,16),precios,niveles)))
json.dump(dict(perfiles=res,precios=precios,niveles=niveles,otros=OTROS,total=total),open('/tmp/economia_resultado.json','w'),ensure_ascii=False,indent=1)
