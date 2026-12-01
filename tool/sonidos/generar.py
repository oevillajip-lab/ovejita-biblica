"""Sonidos de Ovi con instrumentos de la época bíblica: arpa y lira
punteadas (Karplus-Strong), tambor de marco y cuerno tipo shofar, con una
sala reverberante. Escribe WAV a 44,1 kHz en la carpeta dada."""

import sys
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter

SR = 44100
rng = np.random.default_rng(7)


def nota(n):
    """Frecuencia de una nota MIDI."""
    return 440.0 * 2 ** ((n - 69) / 12)


def cuerda(f, dur, brillo=0.5, decaimiento=0.996):
    """Cuerda punteada (arpa/lira): Karplus-Strong con ataque suave."""
    total = int(dur * SR)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    # Púa más suave: se filtra el ruido inicial.
    b, a = butter(2, min(0.99, 0.15 + brillo * 0.6))
    buf = lfilter(b, a, buf)
    out = np.zeros(total)
    for i in range(total):
        j = i % p
        out[i] = buf[j]
        buf[j] = decaimiento * 0.5 * (buf[j] + buf[(j + 1) % p])
    env = np.minimum(1, np.arange(total) / (0.002 * SR))
    return out * env


def cuerno(f, dur, ataque=0.08, vibrato=4.5):
    """Cuerno/shofar: armónicos de metal con vibrato y ataque soplado."""
    t = np.arange(int(dur * SR)) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * vibrato * t) * np.minimum(1, t / 0.3)
    fase = 2 * np.cumsum(np.pi * f * vib) / SR
    s = sum(np.sin(k * fase) / k ** 1.3 for k in range(1, 9))
    env = np.minimum(1, t / ataque) * np.exp(-0.6 * t)
    env *= np.minimum(1, (dur - t) / 0.12)
    soplo = lfilter(*butter(2, [800 / (SR / 2), 3000 / (SR / 2)], 'band'),
                    rng.normal(0, 1, len(t))) * 0.04 * np.exp(-t / 0.15)
    b, a = butter(2, 3500 / (SR / 2))
    return lfilter(b, a, s * env) + soplo


def tambor(dur=0.6, f0=95):
    """Tambor de marco: golpe grave con caída de tono y parche."""
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (1 + 0.6 * np.exp(-t / 0.03))
    cuerpo = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.18)
    parche = lfilter(*butter(2, 2500 / (SR / 2)), rng.normal(0, 1, len(t)))
    return cuerpo + 0.25 * parche * np.exp(-t / 0.02)


def campanilla(f, dur=1.2):
    """Címbalo pequeño / campanilla de bronce."""
    t = np.arange(int(dur * SR)) / SR
    parciales = [(1, 1), (2.76, 0.5), (5.4, 0.25), (8.93, 0.12)]
    s = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * (2 + r))
            for r, a in parciales)
    return s * np.minimum(1, t / 0.003)


def sala(x, seg=1.6, mezcla=0.28):
    """Reverberación de sala de piedra (respuesta sintética)."""
    n = int(seg * SR)
    t = np.arange(n) / SR
    ir = rng.normal(0, 1, n) * np.exp(-t * 6.9 / seg)
    ir = lfilter(*butter(1, 5000 / (SR / 2)), ir)
    ir[0] = 0
    mojado = np.zeros(len(x) + n)
    conv = fftconvolve(x, ir)[: len(x) + n]
    mojado[: len(conv)] = conv
    mojado /= np.max(np.abs(mojado)) + 1e-9
    seco = np.concatenate([x, np.zeros(n)])
    seco /= np.max(np.abs(seco)) + 1e-9
    return (1 - mezcla) * seco + mezcla * mojado


class Pista:
    def __init__(self, dur):
        self.x = np.zeros(int(dur * SR))

    def poner(self, s, en, vol=1.0):
        i = int(en * SR)
        s = s[: max(0, len(self.x) - i)]
        self.x[i:i + len(s)] += vol * s

    def terminar(self, cola=0.25, reverb=1.6, mezcla=0.28, pico=0.89,
                 maximo=None):
        y = sala(self.x, reverb, mezcla)
        # Recorta el silencio del final y deja un cierre suave.
        umbral = np.max(np.abs(y)) * 0.01
        fin = np.nonzero(np.abs(y) > umbral)[0][-1]
        y = y[: min(len(y), fin + int(cola * SR))]
        if maximo is not None:
            y = y[: int(maximo * SR)]
        caida = int(min(0.3, len(y) / SR * 0.3) * SR)
        y[-caida:] *= np.linspace(1, 0, caida) ** 2
        return y / np.max(np.abs(y)) * pico


def guardar(y, ruta):
    datos = (np.clip(y, -1, 1) * 32767).astype(np.int16)
    with wave.open(ruta, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(datos.tobytes())


# Re mayor con sabor antiguo; para perder, Re frigio (Mi bemol a Re).
D3, A3, D4, E4, Fs4, G4, A4, B4, D5, E5, Fs5, A5, D6 = (
    50, 57, 62, 64, 66, 67, 69, 71, 74, 76, 78, 81, 86)


def abrir():
    """Ficha o aviso que se abre: arpa breve hacia arriba."""
    p = Pista(1.0)
    for i, n in enumerate([A4, D5, Fs5, A5]):
        p.poner(cuerda(nota(n), 0.9, brillo=0.55), i * 0.045, 0.55)
    return p.terminar(cola=0.2, reverb=1.2, mezcla=0.25, maximo=0.75)


def pagina():
    """Pasar página del álbum: un toque suave de lira."""
    p = Pista(0.8)
    p.poner(cuerda(nota(D5), 0.7, brillo=0.35, decaimiento=0.994), 0, 0.6)
    p.poner(cuerda(nota(A4), 0.7, brillo=0.3, decaimiento=0.994), 0.03, 0.4)
    return p.terminar(cola=0.15, reverb=1.0, mezcla=0.2, maximo=0.6)


def ganar():
    """Victoria corta: arpegio de arpa, golpe de tambor y campanilla."""
    p = Pista(2.0)
    for i, n in enumerate([D4, Fs4, A4, D5, Fs5]):
        p.poner(cuerda(nota(n), 1.6, brillo=0.6), i * 0.07, 0.6)
    p.poner(tambor(), 0.35, 0.7)
    p.poner(cuerda(nota(A5), 1.4, brillo=0.7), 0.35, 0.55)
    p.poner(cuerda(nota(D4), 1.4, brillo=0.4), 0.35, 0.5)
    p.poner(campanilla(nota(D6)), 0.36, 0.18)
    return p.terminar(cola=0.35, maximo=1.4)


def perder():
    """Derrota breve: dos notas graves que bajan (Mi bemol a Re)."""
    p = Pista(1.3)
    p.poner(cuerda(nota(A3 + 6), 1.0, brillo=0.3, decaimiento=0.993), 0, 0.7)
    p.poner(cuerda(nota(E4 - 1), 1.0, brillo=0.3, decaimiento=0.993), 0.0, 0.4)
    p.poner(cuerda(nota(D4), 1.1, brillo=0.3, decaimiento=0.993), 0.22, 0.7)
    p.poner(cuerda(nota(D3), 1.1, brillo=0.25, decaimiento=0.993), 0.22, 0.6)
    p.poner(tambor(0.5, 70), 0.22, 0.5)
    return p.terminar(cola=0.2, reverb=1.2, mezcla=0.22, maximo=0.9)


def fanfarria(final_alto=True):
    """Fanfarria: llamada de cuernos, tambores y gran acorde de arpa."""
    p = Pista(3.6)
    # Llamada del cuerno (re - la - re), como un shofar festivo.
    llamada = [(D4, 0.0, 0.22), (D4, 0.24, 0.16), (A4, 0.42, 0.3),
               (D5, 0.76, 1.4)]
    for n, en, d in llamada:
        p.poner(cuerno(nota(n), d), en, 0.5)
        p.poner(cuerno(nota(n - 12), d), en, 0.3)
    # Segunda voz en quinta para el acorde final.
    p.poner(cuerno(nota(A4), 1.4), 0.76, 0.35)
    for en in (0.0, 0.24, 0.42, 0.76):
        p.poner(tambor(0.6, 90), en, 0.6)
    p.poner(tambor(0.9, 70), 0.76, 0.8)
    # Glissando de arpa hasta el acorde.
    sube = [D4, E4, Fs4, A4, B4, D5, E5, Fs5, A5]
    for i, n in enumerate(sube):
        p.poner(cuerda(nota(n), 2.2, brillo=0.6), 0.42 + i * 0.035, 0.4)
    for n in ([D4, A4, D5, Fs5, A5, D6] if final_alto else [D4, A4, D5, Fs5]):
        p.poner(cuerda(nota(n), 2.6, brillo=0.65), 0.76, 0.45)
    p.poner(campanilla(nota(D6), 1.8), 0.77, 0.25)
    p.poner(campanilla(nota(A5), 1.8), 0.9, 0.15)
    return p.terminar(cola=0.6, reverb=2.2, mezcla=0.32, maximo=3.0)


def nivel():
    """Subir de nivel: arpegio veloz de lira y cuerno breve."""
    p = Pista(2.4)
    for i, n in enumerate([D4, A4, D5, Fs5, A5, D6]):
        p.poner(cuerda(nota(n), 1.8, brillo=0.65), i * 0.05, 0.5)
    p.poner(cuerno(nota(D5), 1.1, ataque=0.05), 0.3, 0.45)
    p.poner(cuerno(nota(A4), 1.1, ataque=0.05), 0.3, 0.3)
    p.poner(tambor(0.8, 80), 0.3, 0.7)
    p.poner(campanilla(nota(D6), 1.5), 0.31, 0.2)
    return p.terminar(cola=0.45, reverb=1.8, maximo=1.9)


def pezuna(f0=420, dur=0.09):
    """Pisada de pezuña en tierra: toque seco de madera con un poco de pasto."""
    t = np.arange(int(dur * SR)) / SR
    f = f0 * (1 + 0.5 * np.exp(-t / 0.006))
    cuerpo = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.018)
    pasto = lfilter(*butter(2, [1500 / (SR / 2), 6000 / (SR / 2)], 'band'),
                    rng.normal(0, 1, len(t))) * np.exp(-t / 0.012)
    return cuerpo + 0.35 * pasto


def pasos():
    """Patitas: dos pisadas suaves y seguidas (como una oveja al trote)."""
    p = Pista(0.3)
    p.poner(pezuna(440), 0, 0.8)
    p.poner(pezuna(380), 0.075, 0.65)
    return p.terminar(cola=0.04, reverb=0.4, mezcla=0.08, pico=0.8,
                      maximo=0.22)


def deslizar(f1, f2, dur, armonicos=4, curva=0.35):
    """Tono que sube de f1 a f2 (curva rápida al principio)."""
    t = np.arange(int(dur * SR)) / SR
    k = (t / dur) ** curva
    f = f1 * (f2 / f1) ** k
    fase = 2 * np.pi * np.cumsum(f) / SR
    return sum(np.sin(h * fase) / h ** 1.6 for h in range(1, armonicos + 1))


def salto_boing():
    """Salto A: «boing» suave y redondo."""
    p = Pista(0.5)
    t = np.arange(int(0.28 * SR)) / SR
    s = deslizar(260, 620, 0.28, armonicos=3) * (1 + 0.15 * np.sin(2 * np.pi * 28 * t))
    s *= np.minimum(1, t / 0.004) * np.exp(-t / 0.11)
    p.poner(lfilter(*butter(2, 2500 / (SR / 2)), s), 0, 0.8)
    p.poner(pezuna(300, 0.06), 0, 0.35)
    return p.terminar(cola=0.06, reverb=0.5, mezcla=0.1, maximo=0.32)


def salto_cuerda():
    """Salto B: cuerda de lira punteada que se estira hacia arriba."""
    p = Pista(0.5)
    t = np.arange(int(0.3 * SR)) / SR
    s = deslizar(nota(A4), nota(A5), 0.3, armonicos=6, curva=0.5)
    s *= np.minimum(1, t / 0.002) * np.exp(-t / 0.09)
    p.poner(lfilter(*butter(2, 3500 / (SR / 2)), s), 0, 0.8)
    return p.terminar(cola=0.06, reverb=0.6, mezcla=0.14, maximo=0.34)


def salto_flauta():
    """Salto C: flauta de caña que sube, con un toque de tambor al pisar."""
    p = Pista(0.6)
    t = np.arange(int(0.3 * SR)) / SR
    s = deslizar(nota(D5), nota(A5), 0.3, armonicos=2, curva=0.6)
    soplo = lfilter(*butter(2, [1200 / (SR / 2), 5000 / (SR / 2)], 'band'),
                    rng.normal(0, 1, len(t))) * 0.25
    env = np.minimum(1, t / 0.02) * np.exp(-t / 0.12)
    p.poner(lfilter(*butter(2, 4000 / (SR / 2)), (s + soplo) * env), 0.02, 0.7)
    p.poner(tambor(0.25, 120), 0, 0.45)
    return p.terminar(cola=0.06, reverb=0.6, mezcla=0.15, maximo=0.36)


salto = salto_boing


if __name__ == '__main__':
    carpeta = sys.argv[1]
    for nombre, f in [('abrir', abrir), ('pagina', pagina),
                      ('ganar', ganar), ('perder', perder),
                      ('perfecto', fanfarria), ('nivel', nivel),
                      ('pasos', pasos), ('salto', salto)]:
        guardar(f(), f'{carpeta}/{nombre}.wav')
        print('listo', nombre)
