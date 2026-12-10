# Activar "Oye, Luli" con openWakeWord

Lulistrack usa el port nativo Android de openWakeWord y ONNX Runtime para detectar la frase de activación localmente. No requiere AccessKey, Porcupine ni enviar audio a OpenAI.

## Modelo personalizado

Se necesita un clasificador ONNX entrenado específicamente para **"Oye, Luli"** en español (preferentemente voces de español de México).

1. Abre https://openwakeword.com/ y entra al Training Center.
2. Crea la frase exacta **Oye Luli** y selecciona español / español de México si la opción está disponible.
3. Prueba las voces sintéticas y revisa los resultados de precisión y falsas activaciones antes de descargar.
4. Descarga el archivo **ONNX** del clasificador.
5. Colócalo en Android como:

   `android/app/src/main/assets/oye_luli.onnx`

El entrenamiento personalizado de ese servicio usa créditos; revisa el precio y las condiciones de licencia antes de comprar. Los modelos de su biblioteca comunitaria pueden descargarse gratuitamente, pero no sustituyen el modelo personalizado de "Oye, Luli".

## Requisitos y funcionamiento

- Android 8.0 (API 26) o superior.
- Permiso de micrófono.
- El modelo debe ser ONNX compatible con el pipeline de openWakeWord.
- La detección se ejecuta en el dispositivo. El modelo ONNX no necesita conexión ni clave de API.
- La app inicia la detección mientras está abierta y en primer plano; se pausa al pasar a segundo plano para liberar el micrófono y ahorrar batería.
- Al detectar la frase, Lulistrack abre la pantalla de Luli. El reconocimiento del comando posterior usa el servicio de voz del sistema Android.

## Licencia

La plataforma de entrenamiento indica que los modelos generados son para uso personal y no comercial por defecto. Si Lulistrack se distribuye o explota comercialmente, revisa y consigue la licencia comercial correspondiente antes de incluir el modelo.

El archivo del modelo no se incluye en Git para evitar publicar un modelo sin revisar sus condiciones. No agregues claves o credenciales al repositorio.
