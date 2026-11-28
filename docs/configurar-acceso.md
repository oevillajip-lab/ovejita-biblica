# Configurar el acceso (correo y Google)

La app ya tiene las pantallas de crear cuenta, iniciar sesión, entrar con Google y borrar la cuenta. Faltan estos ajustes en los paneles de Supabase y de Google, que solo puede hacer el dueño de las cuentas.

## 1. Dirección de retorno en Supabase

Supabase → proyecto `ovejita-biblica` → **Authentication** → **URL Configuration**:

- **Redirect URLs** → Add URL → `com.ovejitabiblica://login-callback`

Sin esto, después de entrar con Google o de confirmar el correo, el navegador no vuelve a la app.

## 2. Credenciales de Google

1. Entrar a [console.cloud.google.com](https://console.cloud.google.com) y crear un proyecto llamado "Ovejita Bíblica".
2. **APIs y servicios** → **Pantalla de consentimiento de OAuth** → tipo **Externo**. Completar nombre de la app, correo de soporte y logo.
3. **APIs y servicios** → **Credenciales** → **Crear credenciales** → **ID de cliente de OAuth** → tipo **Aplicación web**.
4. En **URI de redireccionamiento autorizados** agregar:
   `https://vpsalqovbrxzeubajsid.supabase.co/auth/v1/callback`
5. Copiar el **ID de cliente** y el **Secreto de cliente**.

## 3. Activar Google en Supabase

Supabase → **Authentication** → **Sign In / Providers** → **Google** → activar, pegar el ID de cliente y el secreto, y guardar.

El secreto de Google queda guardado solo en Supabase. Nunca va en la app ni en GitHub.

## 4. Correos

- Supabase envía los correos de confirmación con un servidor propio que tiene un límite bajo de envíos por hora. Sirve para pruebas.
- Antes de lanzar, conviene conectar un servicio de correo propio (por ejemplo Resend o Brevo, que tienen planes gratuitos) en **Authentication** → **Emails** → **SMTP Settings**.
- Los textos de los correos se pueden traducir al español en **Authentication** → **Emails** → **Templates**.

## Pendiente para iOS

Apple pide ofrecer **"Iniciar sesión con Apple"** cuando una app permite entrar con Google. Se agrega antes de publicar en el App Store, con el mismo sistema.
