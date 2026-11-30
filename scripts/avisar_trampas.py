"""Manda por correo al administrador las alertas de trampa nuevas
(cheat_alerts sin notified_at) y las marca como avisadas. Lo usa la tarea
"Alertas de trampa". El correo de destino sale de admin_config ("alertas").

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


filas = sql("""
select coalesce(json_agg(x order by x.id), '[]') from (
  select a.id, a.reason, a.detail, a.slot,
         to_char(a.created_at at time zone 'America/Asuncion', 'DD/MM/YYYY HH24:MI') as cuando,
         u.email, p.display_name
  from public.cheat_alerts a
  join auth.users u on u.id = a.user_id
  left join public.profiles p on p.user_id = a.user_id
  where a.notified_at is null
  order by a.id limit 200) x
""")
alertas = json.loads(filas or '[]')
if not alertas:
    print('Sin alertas nuevas.')
    raise SystemExit(0)

destino = sql("select value ->> 'correo' from public.admin_config where key = 'alertas'")
if not destino:
    raise SystemExit('Falta el correo del administrador en admin_config (alertas).')

motivos = {
    'partidas_sospechosas': 'Partidas sin conexión con tiempos imposibles, superpuestas o repetidas',
    'saldo_alterado': 'El teléfono mostraba más monedas o espigas que las reales',
    'demasiadas_partidas': 'Mandó demasiadas partidas sin conexión de una vez',
}
lineas = [f'Ovi detectó {len(alertas)} posible(s) trampa(s):', '']
for a in alertas:
    nombre = a.get('display_name') or 'sin nombre'
    lineas += [
        f"• {a['cuando']} — {nombre} ({a['email']}, partida {a['slot']})",
        f"  {motivos.get(a['reason'], a['reason'])}",
        f"  Detalle: {json.dumps(a['detail'], ensure_ascii=False)}",
        '',
    ]
lineas.append('Los premios de esas partidas no se entregaron: el servidor las rechazó.')

msg = EmailMessage()
msg['Subject'] = f'Ovi: {len(alertas)} posible(s) trampa(s)'
msg['From'] = os.environ.get('SMTP_SENDER') or os.environ['SMTP_USER']
msg['To'] = destino
msg.set_content('\n'.join(lineas))

host = os.environ.get('SMTP_HOST') or 'smtp.gmail.com'
port = int(os.environ.get('SMTP_PORT') or 465)
with smtplib.SMTP_SSL(host, port, context=ssl.create_default_context()) as s:
    s.login(os.environ['SMTP_USER'], os.environ['SMTP_PASS'])
    s.send_message(msg)

ids = ','.join(str(a['id']) for a in alertas)
sql(f'update public.cheat_alerts set notified_at = now() where id in ({ids})')
print(f'Correo enviado con {len(alertas)} alerta(s).')
