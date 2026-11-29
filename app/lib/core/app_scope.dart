import 'package:material_ui/material_ui.dart';

import 'app_state.dart';

/// Da acceso al estado de la app desde cualquier pantalla (por ejemplo,
/// desde un minijuego, para saber el personaje del jugador o actualizar los
/// Pasos).
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState? state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(
      scope?.notifier != null,
      'AppScope sin estado (la app aún se conecta)',
    );
    return scope!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
}
