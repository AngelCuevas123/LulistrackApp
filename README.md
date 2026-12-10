# Lulistrack App — 3.0

<p align="center">
  <a href="https://github.com/AngelCuevas123/LulistrackApp/raw/refs/heads/lulistrack-3.0/releases/Lulistrack-v3.0.apk">
    <strong>⬇️ Descargar Lulistrack 3.0 para Android (APK)</strong>
  </a>
</p>

Aplicación móvil para repartidores de **Lulistrack**, una plataforma de gestión y seguimiento de entregas de última milla. Desde la app, el repartidor consulta pedidos, administra sus entregas, visualiza rutas y registra evidencia de entrega. También incorpora herramientas para continuar ciertas tareas sin conexión y sincronizarlas cuando vuelve a estar disponible la red.

> **Versión:** 3.0 · **Plataforma:** Android · **Archivo:** `releases/Lulistrack-v3.0.apk`

## Ecosistema Lulistrack

| Componente | Tecnología | Repositorio |
| --- | --- | --- |
| Aplicación móvil | Flutter y Dart | Este repositorio |
| API y lógica de negocio | FastAPI y Python | [BackendLulistrack](https://github.com/AngelCuevas123/BackendLulistrack/tree/lulistrack-3.0) |
| Panel administrativo | React y Vite | [LulistrackDashboard](https://github.com/AngelCuevas123/LulistrackDashboard/tree/lulistrack-3.0) |
| Autenticación y datos | Supabase Auth y PostgreSQL | Proyecto Supabase |
| Notificaciones push | Firebase Cloud Messaging | Proyecto Firebase |

## Funcionalidades

### Pedidos y entregas
- Inicio de sesión y gestión de sesión mediante Supabase Auth.
- Consulta de pedidos activos/asignados y pedidos disponibles.
- Aceptación de pedidos disponibles y consulta de sus detalles.
- Visualización de mapas y apoyo para consultar rutas y ubicaciones.
- Registro del comprobante de entrega mediante fotografía y firma del destinatario.
- Consulta del historial de entregas completadas.

### Operación sin conexión
- Base de datos local SQLite para conservar información de pedidos e historial.
- Almacenamiento local de evidencias pendientes.
- Cola de entregas que esperan sincronización con el backend.
- Detección de conectividad e intento de sincronización al recuperar la conexión.
- Conservación de los registros pendientes cuando no es posible completar el envío.

La sincronización con el servidor requiere conexión y una sesión válida. Si la sesión caduca, el repartidor debe autenticarse nuevamente.

### Seguridad y ubicación
- Bloqueo biométrico opcional al regresar a la aplicación, si el usuario lo habilita y el dispositivo admite autenticación biométrica.
- Seguimiento de ubicación del repartidor con permisos del sistema y envío de posiciones al backend.
- Pausa y reanudación del seguimiento de ubicación según el ciclo de vida de la aplicación.

### Asistente y experiencia de uso
- Asistente de voz manual con reconocimiento de voz y respuestas habladas en español.
- Controles de retroalimentación háptica para eventos de la aplicación.
- Preferencias de experiencia inmersiva y configuración del asistente.
- Navegación principal animada entre Inicio, Entregas, Historial y Perfil.

### Notificaciones
- Integración con Firebase Cloud Messaging.
- Registro de la instalación/dispositivo para recibir notificaciones.
- Gestión del registro del dispositivo al iniciar y cerrar sesión.

## Tecnologías principales

- **Flutter / Dart:** desarrollo de la aplicación móvil.
- **Supabase Flutter:** autenticación y administración de sesión.
- **Firebase Core / Firebase Messaging:** inicialización de Firebase y notificaciones push.
- **SQLite (sqflite):** persistencia local y operaciones pendientes.
- **connectivity_plus:** detección de conectividad.
- **geolocator:** permisos, lectura y seguimiento de ubicación.
- **flutter_map / latlong2:** visualización cartográfica.
- **speech_to_text / flutter_tts:** reconocimiento de voz y síntesis de voz.
- **local_auth / flutter_secure_storage:** soporte para autenticación local y almacenamiento seguro.
- **image_picker:** captura de evidencia fotográfica.
- **HTTP:** comunicación con la API REST.

## Estructura del proyecto

```text
lib/
├── main.dart
├── firebase_options.dart
├── models/       # Modelos de pedidos y usuarios
├── screens/      # Inicio, rutas, historial, perfil y flujos de entrega
├── services/     # API, autenticación local, ubicación, voz,
│                 # notificaciones, persistencia y sincronización offline
└── widgets/      # Componentes reutilizables

assets/
├── icon/
├── images/
└── voice/

.env.example
pubspec.yaml
```

## Backend y configuración

La aplicación se comunica con la API desplegada:

```text
https://backendlulistrack.onrender.com
```

La URL base y las credenciales públicas de Supabase se configuran mediante variables de entorno.

### Requisitos

- Flutter SDK compatible con la versión indicada en `pubspec.yaml`.
- Android Studio o Visual Studio Code.
- Emulador Android o dispositivo Android físico.
- Proyecto de Supabase configurado.
- Proyecto Firebase configurado para Android.
- Backend de Lulistrack disponible.

### Instalación

Clona la rama 3.0:

```bash
git clone --branch lulistrack-3.0 https://github.com/AngelCuevas123/LulistrackApp.git
cd LulistrackApp
flutter pub get
```

Crea el archivo local de variables de entorno a partir de la plantilla.

**Windows PowerShell**
```powershell
Copy-Item .env.example .env
```

**macOS / Linux**
```bash
cp .env.example .env
```

Configura los valores de tu proyecto en `.env`:

```env
SUPABASE_URL=https://tu-proyecto.supabase.co
SUPABASE_ANON_KEY=tu_clave_publica
API_BASE_URL=https://backendlulistrack.onrender.com
```

La aplicación utiliza la clave pública de Supabase. No agregues claves privadas, contraseñas ni archivos de cuentas de servicio al repositorio.

### Firebase

La configuración de Firebase para la aplicación se encuentra en `lib/firebase_options.dart` y en los archivos nativos correspondientes. El backend requiere su propia configuración de Firebase Admin SDK para enviar notificaciones. No publiques archivos JSON de cuentas de servicio ni claves privadas.

## Análisis y pruebas

Para analizar el proyecto y ejecutar las pruebas automatizadas disponibles:

```bash
flutter analyze
flutter test
```

Los resultados pueden variar según las versiones del SDK, las dependencias y la configuración local de Firebase y Supabase.

## Compilar APK

```bash
flutter build apk --release
```

El APK de compilación se genera en:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Para publicar una nueva versión en este repositorio, coloca el APK en `releases/` y actualiza el enlace de descarga de la parte superior del README.

## Repositorios y enlaces

- [Aplicación móvil — rama 3.0](https://github.com/AngelCuevas123/LulistrackApp/tree/lulistrack-3.0)
- [Backend — rama 3.0](https://github.com/AngelCuevas123/BackendLulistrack/tree/lulistrack-3.0)
- [Dashboard — rama 3.0](https://github.com/AngelCuevas123/LulistrackDashboard/tree/lulistrack-3.0)
- [Dashboard desplegado](https://lulistrack-dashboard.vercel.app)
- [Documentación de la API](https://backendlulistrack.onrender.com/docs)

---

**Lulistrack 3.0** — tecnología móvil para la operación y el seguimiento de entregas de última milla.
