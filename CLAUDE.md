# Reglas del proyecto Ovi: aventura bíblica

## Calidad: nunca parches
- Ningún error, advertencia o falla se ignora, se apaga, se silencia ni se
  esquiva. Siempre se busca la causa real, se arregla y se verifica.
- Prohibido desactivar controles (lint, tests, análisis) para que algo pase.
- Prohibido `// ignore:` u otros silenciadores salvo que la causa esté
  documentada y no exista alternativa correcta; en ese caso se consulta antes.
- El código queda ordenado, limpio y sin advertencias (`flutter analyze`
  sin issues, tests en verde, compilación sin errores).

## Trabajo
- Responder siempre en español.
- Secretos solo en el servidor o en GitHub Secrets; nunca en el código ni en
  el teléfono.
- La lógica de economía se valida en el servidor.
- Contenido (historias, accesorios, preguntas) va por servidor / carpeta
  `contenido/`; se compila solo para cambios de app.
