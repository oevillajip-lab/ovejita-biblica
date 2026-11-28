/// Valores públicos de conexión.
///
/// Por defecto apuntan al proyecto de Supabase `ovejita-biblica`. Se pueden
/// cambiar al compilar con `--dart-define` (por ejemplo, para un proyecto de
/// pruebas). Aquí solo van valores que pueden estar en el teléfono: la URL y
/// la clave PUBLICABLE, que por sí sola no da permisos. Las claves secretas
/// viven únicamente en el servidor (ver docs/seguridad.md).
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://vpsalqovbrxzeubajsid.supabase.co',
  );

  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_HkpyYHviFAaZ5H8aO-tebw_L_I0Bhcy',
  );

  /// Dirección a la que vuelve la app después de entrar con Google o de
  /// confirmar el correo. Debe estar en Supabase → Authentication → URL
  /// Configuration → Redirect URLs, y en AndroidManifest.xml / Info.plist.
  static const authRedirectUrl = 'com.ovejitabiblica://login-callback';

  static bool get hasSupabase =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}
