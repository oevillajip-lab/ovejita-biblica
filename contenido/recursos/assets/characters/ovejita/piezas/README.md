# Piezas de la ovejita

Recortadas de `../referencia/hoja-piezas-cuerpo-v1.jpg` (generada con Gemini a partir del diseño aprobado).

- El cuerpo es el mismo para la ovejita y el ovejito. Las piezas marcadas con `"solo": "ovejita"` en `armado.json` (mejillas rosadas) no se dibujan en el ovejito.
- `armado.json` indica dónde va cada pieza en un lienzo de 900 × 1220 y en qué orden se dibujan (de atrás hacia adelante).
- Cara de la ovejita (ojos con pestañas) en `../cara/`; cara del ovejito (mechón, cejas, ojos sin pestañas) en `../../ovejito/cara/`; bocas y símbolos compartidos en `../../comun/`.
- Falta: accesorios (hoja 4).
- Después de agregar o cambiar piezas: `python3 tool/manifiesto_piezas.py` (actualiza los `partes.json`).
