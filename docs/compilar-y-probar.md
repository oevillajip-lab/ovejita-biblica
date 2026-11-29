# Compilar y probar la app

El mismo código de Flutter sirve para **Android y para iOS**. Lo único que cambia es cómo se compila y se firma para cada tienda.

## Android: descargar el APK de prueba

Cada vez que se sube un cambio a la carpeta `app/` en `main`, GitHub compila el APK solo.

1. Entrar al repositorio en GitHub → pestaña **Actions**.
2. Tocar la última ejecución de **"Android (APK de prueba)"** que esté en verde.
3. Bajar hasta **Artifacts** y descargar **ovejita-biblica-apk** (viene en un .zip).
4. Descomprimir y abrir `app-release.apk` en el teléfono. Android pedirá permiso para "instalar apps de origen desconocido": aceptarlo solo para esta instalación.

También se puede lanzar a mano: Actions → "Android (APK de prueba)" → **Run workflow**.

Este APK está firmado con una clave de prueba: sirve para probar, no para subir a Google Play.

## iOS

- **Comprobar que compila:** Actions → "iOS (comprobar compilación)" → **Run workflow**. Usa una máquina Mac de GitHub y no necesita cuenta de Apple.
- **Instalar en un iPhone o publicar:** hace falta una cuenta de **Apple Developer** (de pago anual) y firmar la app. Se puede hacer desde una Mac con Xcode o con un servicio de compilación en la nube (por ejemplo Codemagic). Se configura cuando estemos cerca de publicar.

## Probar en una computadora

Con Flutter instalado y el teléfono conectado por cable (con la depuración USB activada):

```bash
cd app
flutter pub get
flutter run
```

## Antes de publicar en Google Play (pendiente)

- Crear la **clave de firma** propia (keystore) y guardarla como secreto en GitHub, nunca en el repositorio.
- Compilar en formato **App Bundle** (`flutter build appbundle`), que es el que pide Google Play.
- Cambiar el identificador de la app si se decide un nombre final (hoy: `com.ovejitabiblica.ovejita_biblica`).
