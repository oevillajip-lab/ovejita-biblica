// Arranque de la web app: el juego se dibuja dentro de #ovi (ver index.html).
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async (motor) => {
    const app = await motor.initializeEngine({
      hostElement: document.getElementById('ovi'),
    });
    await app.runApp();
  },
});
