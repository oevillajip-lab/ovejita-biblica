import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../interfaz/interfaz.dart';

/// Resultado de crear una cuenta con correo.
enum SignUpResult {
  /// Ese correo ya tiene cuenta (por ejemplo, creada con Google).
  alreadyRegistered,

  /// La cuenta quedó creada y la sesión iniciada.
  signedIn,

  /// Supabase envió un correo de confirmación; hay que abrirlo para entrar.
  confirmationEmailSent,
}

/// Todo lo relacionado con la cuenta del jugador. Las pantallas no hablan
/// directamente con Supabase Auth: pasan por aquí.
class AuthService {
  AuthService(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  Session? get currentSession => _auth.currentSession;

  User? get currentUser => _auth.currentUser;

  Stream<AuthState> get onAuthStateChange => _auth.onAuthStateChange;

  Future<SignUpResult> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: Env.authRedirectUrl,
    );
    if (response.session != null) return SignUpResult.signedIn;
    // Correo ya registrado (por ejemplo con Google): Supabase responde bien
    // pero sin identidades y no manda ningún correo.
    if (response.user?.identities?.isEmpty ?? false) {
      return SignUpResult.alreadyRegistered;
    }
    return SignUpResult.confirmationEmailSent;
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> sendPasswordReset(String email) async {
    await _auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: Env.authRedirectUrl,
    );
  }

  /// Confirma la cuenta (o el cambio de contraseña) con el código de 6
  /// números que llega por correo. Si es correcto, la sesión se inicia.
  Future<void> verifyEmailCode({
    required String email,
    required String code,
    required bool recovery,
  }) async {
    await _auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: recovery ? OtpType.recovery : OtpType.signup,
    );
  }

  /// Vuelve a mandar el código de confirmación de la cuenta.
  Future<void> resendSignupCode(String email) async {
    await _auth.resend(type: OtpType.signup, email: email.trim());
  }

  /// Cambia la contraseña de la sesión actual.
  Future<void> updatePassword(String password) async {
    await _auth.updateUser(UserAttributes(password: password));
  }

  /// Abre el navegador para entrar con Google. Al terminar, Google vuelve a la
  /// app por [Env.authRedirectUrl] y la sesión se inicia sola.
  Future<void> signInWithGoogle() async {
    await _auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: Env.authRedirectUrl,
    );
  }

  Future<void> signOut() => _auth.signOut();

  /// Borra la cuenta y todos sus datos. Lo hace la función del servidor
  /// `delete-account`, porque necesita permisos que la app no tiene.
  Future<void> deleteAccount() async {
    await _client.functions.invoke('delete-account', method: HttpMethod.post);
    await _auth.signOut();
  }
}

/// Convierte los errores de Supabase en mensajes claros para el jugador.
String friendlyAuthError(Object error) {
  final raw = error.toString().toLowerCase();
  if (raw.contains('socketexception') ||
      raw.contains('host lookup') ||
      raw.contains('network')) {
    return Interfaz.t(
      'auth.auth_service.no_hay_conexion_a_internet_revisa',
      'No hay conexión a internet. Revisa tu conexión y vuelve a intentar.',
    );
  }
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return Interfaz.t(
        'auth.auth_service.el_correo_o_la_contrasena_no',
        'El correo o la contraseña no son correctos.',
      );
    }
    if (message.contains('already registered') ||
        message.contains('already been registered')) {
      return Interfaz.t(
        'auth.auth_service.ya_existe_una_cuenta_con_ese',
        'Ya existe una cuenta con ese correo. Prueba iniciar sesión.',
      );
    }
    if (message.contains('email not confirmed')) {
      return Interfaz.t(
        'auth.auth_service.falta_confirmar_tu_correo_revisa_tu',
        'Falta confirmar tu correo. Revisa tu bandeja de entrada.',
      );
    }
    if (message.contains('password should be')) {
      return Interfaz.t(
        'auth.auth_service.la_contrasena_es_muy_corta_usa',
        'La contraseña es muy corta. Usa al menos 8 caracteres.',
      );
    }
    if (message.contains('invalid format') ||
        message.contains('unable to validate email')) {
      return Interfaz.t(
        'auth.auth_service.ese_correo_no_es_valido_revisa',
        'Ese correo no es válido. Revisa que esté bien escrito.',
      );
    }
    if (message.contains('token has expired') ||
        message.contains('otp') ||
        message.contains('invalid token')) {
      return Interfaz.t(
        'auth.auth_service.el_codigo_no_es_correcto_o',
        'El código no es correcto o ya venció. Pide uno nuevo.',
      );
    }
    if (message.contains('same password') ||
        message.contains('different from the old')) {
      return Interfaz.t(
        'auth.auth_service.la_contrasena_nueva_tiene_que_ser',
        'La contraseña nueva tiene que ser distinta a la anterior.',
      );
    }
    if (message.contains('rate limit')) {
      return Interfaz.t(
        'auth.auth_service.hubo_demasiados_intentos_espera_unos_minutos',
        'Hubo demasiados intentos. Espera unos minutos y vuelve a probar.',
      );
    }
    return error.message;
  }
  return Interfaz.t(
    'auth.auth_service.algo_salio_mal_revisa_tu_conexion',
    'Algo salió mal. Revisa tu conexión y vuelve a intentar.',
  );
}
