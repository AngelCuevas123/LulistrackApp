# Configurar "Oye, Luli" (detección local)

La detección de la frase de activación se ejecuta en el dispositivo con Porcupine. No envía audio a OpenAI.

## Archivos necesarios

1. En Picovoice Console crea una palabra clave personalizada con la frase **Oye Luli**.
2. Descarga el archivo de palabra clave para **Android** y guárdalo como:
   `assets/voice/oye_luli_android.ppn`
3. Descarga el modelo de parámetros de Porcupine para **español** y guárdalo como:
   `assets/voice/porcupine_params_es.pv`
4. Obtén tu AccessKey desde Picovoice Console y agrégala únicamente al archivo local `.env`:
   `PICOVOICE_ACCESS_KEY=tu_access_key`

No compartas ni subas el AccessKey a GitHub. No agregues los archivos privados de modelo a commits públicos si las condiciones de tu cuenta/licencia no lo permiten.

## Activación

La opción **Asistente de voz** en Experiencia inmersiva habilita la escucha de la frase de activación mientras Lulistrack está abierto y en primer plano. Al detectar "Oye, Luli", se abre la pantalla del asistente. El micrófono de comandos se libera antes de iniciar el reconocimiento de voz para evitar que dos motores lo utilicen simultáneamente.

Si falta la clave o alguno de los dos modelos, la aplicación conserva el botón manual del asistente y registra un mensaje de configuración en la consola; no se bloquea el inicio de sesión.
