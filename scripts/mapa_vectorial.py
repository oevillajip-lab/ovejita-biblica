# Dibuja el mapa general desde datos geográficos reales (Natural Earth):
# costas, ríos y lagos exactos. Necesita los geojson de
# github.com/nvkelso/natural-earth-vector en /tmp/ne (land, lakes,
# rivers_lake_centerlines). Uso: python3 scripts/mapa_vectorial.py
import json, math, cairo, random
from shapely.geometry import shape, box, mapping
from shapely.ops import unary_union
LON0,LON1,LAT0,LAT1=10.0,58.0,20.0,45.5
W=4096; K=math.cos(math.radians(33)); H=round(W*(LAT1-LAT0)/((LON1-LON0)*K))
def P(lon,lat): return ((lon-LON0)/(LON1-LON0)*W, (LAT1-lat)/(LAT1-LAT0)*H)
B=box(LON0-2,LAT0-2,LON1+2,LAT1+2)
def load(n):
    return [ (f['properties'],shape(f['geometry'])) for f in json.load(open(f'/tmp/ne/{n}.geojson'))['features']]
land=unary_union([g.intersection(B) for p,g in load('ne_10m_land') if g.intersects(B)]).simplify(0.015)
land=unary_union([h for h in land.geoms if h.area>0.0025])
MOD=('Reservoir','Dam','Baraj','Nasser','Assad','Tharthar','Habbaniyah','Razazah','Syvash','Saksak','Hammar','Bitter','Aral','Sarygamysh','Barsakelmes')
lakes=[(p,g.intersection(B)) for p,g in load('ne_10m_lakes') if g.intersects(B) and g.area>0.004 and p.get('name') and not any(m in p['name'] for m in MOD)]
ds=[g for p,g in lakes if p['name']=='Dead Sea']; lakes=[(p,g) for p,g in lakes if p['name']!='Dead Sea']
lakes.append(({'name':'Dead Sea'},unary_union(ds).convex_hull))
riv=[(p,g.intersection(B)) for p,g in load('ne_10m_rivers_lake_centerlines') if g.intersects(B)]
keep=('Nile','Tigris','Euphrates','Jordan','Orontes','Halys','Kizil','Tiber','Karun','Araks','Sangarius','Blue Nile','White Nile','Atbara','Rosetta','Damietta','Shatt')
riv=[(p,g) for p,g in riv if p.get('name') and any(k in p['name'] for k in keep)]
print(H, sorted({p['name'] for p,g in riv}))
print([p.get('name') for p,g in lakes])
S=cairo.ImageSurface(cairo.FORMAT_RGB24,W,H); c=cairo.Context(S)
def path(g):
    if g.geom_type in('Polygon',):
        for ring in [g.exterior,*g.interiors]:
            pts=list(ring.coords); c.move_to(*P(*pts[0][:2]))
            for q in pts[1:]: c.line_to(*P(*q[:2]))
            c.close_path()
    elif hasattr(g,'geoms'):
        for h in g.geoms: path(h)
    elif g.geom_type=='LineString':
        pts=list(g.coords); c.move_to(*P(*pts[0][:2]))
        for q in pts[1:]: c.line_to(*P(*q[:2]))
# mar con degradado
gr=cairo.LinearGradient(0,0,0,H); gr.add_color_stop_rgb(0,0.13,0.55,0.86); gr.add_color_stop_rgb(1,0.10,0.48,0.80)
c.set_source(gr); c.paint()
# franja clara de costa
for d,col in ((0.45,(0.24,0.64,0.91)),(0.2,(0.40,0.76,0.95))):
    path(land.buffer(d).buffer(-0.12).simplify(0.03)); c.set_source_rgb(*col); c.fill()
# tierra: arena con verde al norte
path(land); c.save(); c.clip()
gl=cairo.LinearGradient(0,P(0,41)[1],0,P(0,33)[1])
gl.add_color_stop_rgb(0,0.58,0.78,0.30); gl.add_color_stop_rgb(1,0.96,0.78,0.42)
c.set_source(gl); c.paint()
# valles fértiles verdes junto a los ríos y la costa del Levante
fert=unary_union([g.buffer(0.35) for p,g in riv if any(k in p['name'] for k in('Nile','Tigris','Euphrates','Jordan','Orontes','Karun','Rosetta','Damietta','Shatt'))])
lev=box(34,31,37,37.5).intersection(land.buffer(0)).difference(land.buffer(-0.45))
path(unary_union([fert,lev]).buffer(0.15).buffer(-0.1)); c.set_source_rgba(0.66,0.82,0.33,0.85); c.fill()
# textura suave de dunas/montañas: trazos
random.seed(3); c.set_line_cap(cairo.LINE_CAP_ROUND)
for _ in range(1400):
    lon=random.uniform(LON0,LON1); lat=random.uniform(LAT0,LAT1)
    from shapely.geometry import Point
    if not land.contains(Point(lon,lat)) or fert.contains(Point(lon,lat)): continue
    x,y=P(lon,lat); l=random.uniform(14,34)
    c.move_to(x-l,y+4); c.curve_to(x-l/3,y-8,x+l/3,y-8,x+l,y+4)
    c.set_source_rgba(0.55,0.36,0.18,0.28); c.set_line_width(3); c.stroke()
c.restore()
# contorno de tierra
path(land); c.set_source_rgb(0.17,0.14,0.12); c.set_line_width(6); c.set_line_join(cairo.LINE_JOIN_ROUND); c.stroke()
# ríos
for p,g in riv:
    w=7 if any(k in p['name'] for k in('Nile','Tigris','Euphrates')) else 5
    path(g); c.set_source_rgb(0.12,0.30,0.45); c.set_line_width(w+4); c.stroke()
    path(g); c.set_source_rgb(0.20,0.62,0.90); c.set_line_width(w); c.stroke()
# lagos
for p,g in lakes:
    path(g); c.set_source_rgb(0.20,0.62,0.90); c.fill_preserve(); c.set_source_rgb(0.17,0.14,0.12); c.set_line_width(4); c.stroke()
S.write_to_png('/tmp/vmap/vector.png')
json.dump({'lon0':LON0,'lon1':LON1,'lat0':LAT0,'lat1':LAT1,'w':W,'h':H},open('/tmp/vmap/proy.json','w'))
