"""Manda por correo al administrador los errores nuevos de la app
(errores_app sin avisar), agrupados por dónde pasaron, y recién después
de mandarlo los marca como avisados. Lo usa la tarea
"Errores de la app". Si no hay errores nuevos no manda nada.

Variables: DB_URL, SMTP_USER, SMTP_PASS y opcionales SMTP_HOST, SMTP_PORT,
SMTP_SENDER.
"""
import json
import os
import smtplib
import ssl
import subprocess
from email.message import EmailMessage

DB = os.environ['DB_URL']


def sql(q):
    return subprocess.run(['psql', DB, '-qtAX', '-c', q], check=True,
                          capture_output=True, text=True).stdout.strip()


destino = sql("select value ->> 'correo' from public.admin_config where key = 'alertas'")
if not destino:
    raise SystemExit('Falta el correo del administrador en admin_config (alertas).')

def enviar(asunto, texto):
    if not (os.environ.get('SMTP_USER') and os.environ.get('SMTP_PASS')):
        raise SystemExit('Faltan los secretos SMTP_USER y SMTP_PASS para mandar el correo.')
    msg = EmailMessage()
    msg['Subject'] = asunto
    msg['From'] = os.environ.get('SMTP_SENDER') or os.environ['SMTP_USER']
    msg['To'] = destino
    msg.set_content(texto)
    host = os.environ.get('SMTP_HOST') or 'smtp.gmail.com'
    port = int(os.environ.get('SMTP_PORT') or 465)
    with smtplib.SMTP_SSL(host, port, context=ssl.create_default_context()) as s:
        s.login(os.environ['SMTP_USER'], os.environ['SMTP_PASS'])
        s.send_message(msg)


# Correo de prueba (botón de la tarea): comprueba que el envío funciona.
if os.environ.get('PRUEBA') == 'true':
    enviar('Ovi: correo de prueba', 'Si te llegó este correo, los avisos de errores de Ovi funcionan.')
    print(f'Correo de prueba enviado a {destino}.')
    raise SystemExit(0)

filas = sql("""
select coalesce(json_agg(x), '[]') from (
  select donde, mensaje, version, veces, jugadores, pila, hasta_id,
         to_char(ultima at time zone 'America/Asuncion', 'DD/MM/YYYY HH24:MI') as cuando
  from public.errores_por_avisar()) x
""")
errores = json.loads(filas or '[]')
if not errores:
    print('Sin errores nuevos.')
    raise SystemExit(0)

lineas = [f'La app tuvo {len(errores)} error(es) nuevo(s):', '']
for e in errores:
    lineas += [
        f"• {e['donde']} — {e['mensaje']}",
        f"  {e['veces']} vez/veces, {e['jugadores']} jugador(es), versión {e['version'] or '?'}, último {e['cuando']}",
    ]
    pila = (e.get('pila') or '').strip().splitlines()[:6]
    lineas += [f'    {p}' for p in pila]
    lineas.append('')

if not (os.environ.get('SMTP_USER') and os.environ.get('SMTP_PASS')):
    # Sin correo configurado: los errores quedan en el registro de la tarea,
    # sin marcarse como avisados, y la tarea queda en rojo para que se note.
    print('\n'.join(lineas))
    raise SystemExit('Faltan los secretos SMTP_USER y SMTP_PASS para mandar el correo.')

enviar(f'Ovi: {len(errores)} error(es) nuevo(s) en la app', '\n'.join(lineas))
hasta = max(int(e['hasta_id']) for e in errores)
sql(f'select public.errores_avisados({hasta})')
print(f'Correo enviado con {len(errores)} error(es).')
