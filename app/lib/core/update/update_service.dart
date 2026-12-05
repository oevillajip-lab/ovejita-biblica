import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errores/errores.dart';
import '../interfaz/interfaz.dart';

/// Versión publicada en el servidor.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.url,
    required this.sha256,
    required this.notes,
    required this.required,
  });

  final String version;
  final int build;
  final String? url;
  final String? sha256;
  final String notes;
  final bool required;

  factory AppRelease.fromJson(Map<String, dynamic> j) => AppRelease(
    version: (j['version'] as String?) ?? '1.0.0',
    build: (j['build'] as num?)?.toInt() ?? 0,
    url: j['url'] as String?,
    sha256: j['sha256'] as String?,
    notes: (j['notes'] as String?) ?? '',
    required: j['required'] == true,
  );
}

/// Busca, descarga y abre el instalador de las versiones nuevas (Android).
/// Lo publicado lo decide solo la tarea "Publicar versión" de GitHub.
class UpdateService {
  UpdateService(this._client);

  final SupabaseClient _client;

  static PackageInfo? _info;

  /// Versión instalada (la que se muestra, sin número de compilación).
  static Future<String> installedVersion() async =>
      (_info ??= await PackageInfo.fromPlatform()).version;

  static Future<int> installedBuild() async =>
      int.tryParse((_info ??= await PackageInfo.fromPlatform()).buildNumber) ??
      0;

  /// Borra los instaladores descargados antes (cada actualización deja uno
  /// de ~50 MB en el teléfono). Se llama al abrir el juego: la versión que
  /// está corriendo ya se instaló, así que ninguno hace falta.
  static Future<void> limpiarDescargas() async {
    if (!Platform.isAndroid) return;
    final dir = await getTemporaryDirectory();
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      final nombre = f.uri.pathSegments.lastWhere(
        (s) => s.isNotEmpty,
        orElse: () => '',
      );
      if (f is File && nombre.startsWith('ovi-') && nombre.endsWith('.apk')) {
        await f.delete();
      }
    }
  }

  /// La versión publicada si es más nueva que la instalada; si no, null.
  Future<AppRelease?> check() async {
    if (!Platform.isAndroid) return null;
    final data = await _client.rpc('get_app_release');
    if (data is! Map) return null;
    final release = AppRelease.fromJson(Map<String, dynamic>.from(data));
    if (release.url == null || release.sha256 == null) return null;
    if (release.build <= await installedBuild()) return null;
    return release;
  }

  /// Descarga el APK informando el avance (0 a 1), verifica la huella y
  /// abre el instalador de Android. Lanza [UpdateFailed] si algo sale mal.
  Future<void> downloadAndInstall(
    AppRelease release,
    void Function(double progress) onProgress,
  ) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/ovi-${release.version}-${release.build}.apk',
    );
    final http = HttpClient();
    try {
      final request = await http.getUrl(Uri.parse(release.url!));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw UpdateFailed(
          Interfaz.t(
            'update.update_service.no_se_pudo_descargar_la_actualizacion',
            'No se pudo descargar la actualización.',
          ),
        );
      }
      final total = response.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress(received / total);
      }
      await sink.close();
    } on UpdateFailed {
      rethrow;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'update_service.downloadAndInstall');
      throw UpdateFailed(
        Interfaz.t(
          'update.update_service.se_corto_la_descarga_revisa_tu',
          'Se cortó la descarga. Revisa tu conexión.',
        ),
      );
    } finally {
      http.close();
    }

    final digest = await sha256.bind(file.openRead()).first;
    if (digest.toString() != release.sha256!.toLowerCase()) {
      await file.delete();
      throw UpdateFailed(
        Interfaz.t(
          'update.update_service.el_archivo_descargado_no_es_el',
          'El archivo descargado no es el publicado. Intenta de nuevo.',
        ),
      );
    }
    onProgress(1);
    final result = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw UpdateFailed(
        Interfaz.f(
          'update.update_service.permite_instalar',
          'Para actualizar, permite instalar apps de esta fuente y toca de nuevo Actualizar. ({1})',
          [result.message],
        ),
      );
    }
  }
}

class UpdateFailed implements Exception {
  const UpdateFailed(this.message);
  final String message;
  @override
  String toString() => message;
}
