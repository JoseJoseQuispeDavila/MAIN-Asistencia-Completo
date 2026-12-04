# MAIN Asistencia

Aplicación de demostración en Flutter y Dart. Incluye modo claro y oscuro, un panel para personal, otro para el encargado y una consola de MAIN para dar de alta empresas. Las cuentas ficticias se crean al abrir la aplicación por primera vez.

## Modo con Firebase en Android

El modo conectado usa Firebase Authentication y Cloud Firestore. Consulta
[CONFIGURAR FIREBASE.txt](CONFIGURAR%20FIREBASE.txt) para vincular Android y crear
la primera cuenta administradora. El modo de demostración con datos locales
sigue disponible si abres la app sin configurar Firebase.

## Demo web en Windows

- **Abrir.** Haz doble clic en **Abrir demo web.cmd**. Se abrirá el navegador en http://127.0.0.1:8731/. Mantén la ventana de la terminal abierta. Dart debe estar disponible en el PATH con la instalación de Flutter.
- **Actualizar.** Edita el proyecto Flutter desde Android Studio. Los archivos compilados de **demo_web** se regeneran al ejecutar **Actualizar demo web.cmd**. Cuando termine, recarga la pestaña.
- **Datos.** En el mismo navegador y la misma dirección local se conservan las cuentas, las marcaciones y el tema. Android y otros navegadores o computadoras tienen sus propios datos.

## Ejecutar en Android Studio

1. Instala Flutter 3.47.1 o una versión compatible con Dart 3.13.1. En Android Studio, habilita el plugin Flutter y su dependencia Dart.
2. En el SDK Manager de Android Studio, instala la plataforma Android que solicita Gradle, Android SDK Build-Tools, Platform-Tools y Android SDK Command-line Tools. Ejecuta `flutter doctor -v` y revisa los requisitos Android pendientes. Puedes revisar las licencias con `flutter doctor --android-licenses`.
3. Abre la carpeta **main_asistencia**, donde está **pubspec.yaml**. Ejecuta `flutter pub get` en la terminal.
4. Selecciona un emulador iniciado desde Device Manager o conecta un celular con depuración USB. Abre **lib/main.dart** y pulsa **Run ▶**.

Para probar en una computadora con Edge instalado, ejecuta `flutter run -d edge --web-port 8732`. Para las pruebas automáticas usa `flutter test`.

## Cuentas de demostración

| Acceso rápido | Correo | Contraseña |
| --- | --- | --- |
| Encargado · Valeria Rojas | admin@main.demo | Main2026! |
| Personal · Ana Flores | ana@main.demo | Main2026! |
| Administración de MAIN | main@main.demo | Main2026! |

En la pantalla de ingreso, despliega «Accesos de demo» y selecciona un perfil para iniciar sesión. El icono de salida en la barra superior permite cambiar de cuenta. El icono de luna o sol cambia el tema.

## Guion para la capacitación

1. Entra como **Encargado**. En **Personal → Registrar personal**, crea una trabajadora ficticia con su correo, contraseña, área, sede y turno.
2. Cierra sesión e ingresa con las credenciales nuevas. En **Mi jornada**, pulsa **Marcar entrada**. Consulta **Historial**.
3. En **Solicitudes → Nueva solicitud**, elige **Corrección → Salida**. Para una demostración inmediata, selecciona una hora entre la entrada y el momento actual. Para practicar con una jornada anterior, usa la cuenta de Ana, que tiene una entrada de ayer a las 09:00 sin salida. Solicita las 18:00 de ayer y escribe el motivo.
4. Como **Encargado**, abre **Solicitudes**, toca la solicitud pendiente, elige **Aprobar**, registra el motivo y confirma.
5. Vuelve a la cuenta que envió la solicitud. En **Historial** aparecerá la salida y en **Avisos** verás la decisión. El encargado puede exportar el reporte desde **Reportes → Descargar Excel**.
6. Para probar otra empresa, entra como **MAIN**, pulsa **Crear empresa y encargado** y accede con el correo y la contraseña que acabas de registrar.

## Diario del personal

Desde Mi jornada → Mi diario, cada persona puede escribir una nota y adjuntar una foto o la ubicación actual. Los adjuntos son opcionales. En Android, la cámara y la ubicación corresponden al dispositivo en uso. Cada entrada se guarda localmente y aparece en el diario de su autor.

## Alcance de la demo

Los datos y el tema se conservan localmente en la instalación o en el perfil del navegador. Para demostrar la interacción entre roles, cambia de cuenta en ese mismo entorno. Cada empresa ve sus propios registros. Se requiere un servicio de autenticación, una base de datos compartida y autorización en servidor para operar con varias computadoras o celulares y datos reales. Los avisos aparecen dentro de la aplicación. Los turnos son semanales y se desarrollan dentro del mismo día.

