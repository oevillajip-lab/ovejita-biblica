import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';

/// Resultado de crear una cuenta con correo.
enum SignUpResult {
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
    return response.session != null
        ? SignUpResult.signedIn
        : SignUpResult.confirmationEmailSent;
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
    return 'No hay conexión a internet. Revisa tu conexión y vuelve a intentar.';
  }
  if (error is AuthException) {
    final message = error.message.toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'El correo o la contraseña no son correctos.';
    }
    if (message.contains('already registered') ||
        message.contains('already been registered')) {
      return 'Ya existe una cuenta con ese correo. Prueba iniciar sesión.';
    }
    if (message.contains('email not confirmed')) {
      return 'Falta confirmar tu correo. Revisa tu bandeja de entrada.';
    }
    if (message.contains('password should be')) {
      return 'La contraseña es muy corta. Usa al menos 8 caracteres.';
    }
    if (message.contains('rate limit')) {
      return 'Hubo demasiados intentos. Espera unos minutos y vuelve a probar.';
    }
    return error.message;
  }
  return 'Algo salió mal. Revisa tu conexión y vuelve a intentar.';
}
