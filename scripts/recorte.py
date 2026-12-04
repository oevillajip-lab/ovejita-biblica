"""Recorte limpio sobre fondo blanco: sin halo ni sierras blancas.
1) fondo = blanco conectado al borde (más huecos elegidos);
2) el borde se come unos píxeles (lo mezclado con blanco) y se suaviza;
3) en la franja del borde, el color se 'desblanquea' (quita la mezcla con blanco)."""
from PIL import Image, ImageFilter
import numpy as np
from scipy import ndimage

def mascara(a, huecos_min=None, zona=None):
    near=(a.min(axis=2)>225)&((a.max(axis=2)-a.min(axis=2))<25)
    lab,n=ndimage.label(near)
    border=set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])))-{0}
    bg=np.isin(lab,list(border))
    if huecos_min:
        sz=ndimage.sum(near,lab,range(1,n+1))
        ids=[i+1 for i,s in enumerate(sz) if s>=huecos_min and (i+1) not in border]
        bg|=np.isin(lab,ids)
    return ~bg

def limpiar(img, fg, comer=3):
    a=np.array(img.convert('RGB')).astype(float)
    fg=ndimage.binary_opening(fg,iterations=1)
    core=ndimage.binary_erosion(fg,iterations=comer)
    fl,fn=ndimage.label(core)
    if fn:
        s=ndimage.sum(core,fl,range(1,fn+1)); core=np.isin(fl,[i+1 for i,v in enumerate(s) if v>200])
    al=Image.fromarray((core*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))
    al=np.array(al).astype(float)/255
    # desblanquear: en la franja semitransparente, oscurecer lo que quedó mezclado con blanco
    band=(al>0)&(al<1)
    rgb=a.copy()
    if band.any():
        # vecino interior más cercano: su color reemplaza al del borde
        dist,(iy,ix)=ndimage.distance_transform_edt(~ndimage.binary_erosion(core,iterations=1),return_indices=True)
        rgb[band]=a[iy[band],ix[band]]
    out=np.dstack([rgb,al*255]).clip(0,255).astype(np.uint8)
    return Image.fromarray(out,'RGBA')

def recortar(rgba, alto=None, ancho=None):
    bb=rgba.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()
    r=rgba.crop(bb)
    if alto: r=r.resize((round(r.width*alto/r.height),alto),Image.LANCZOS)
    return r
