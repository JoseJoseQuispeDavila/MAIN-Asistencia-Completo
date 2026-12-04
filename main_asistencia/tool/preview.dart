import 'dart:io';

const demoPort = 8731;
const demoUrl = 'http://127.0.0.1:$demoPort/';
const mimeTypes = {
  'css': 'text/css',
  'html': 'text/html',
  'js': 'application/javascript',
  'json': 'application/json',
  'png': 'image/png',
  'svg': 'image/svg+xml',
  'wasm': 'application/wasm',
  'woff2': 'font/woff2',
};

Future<void> main(List<String> args) async {
  final root = Directory.fromUri(Platform.script.resolve('../demo_web/'));
  if (!File.fromUri(root.uri.resolve('index.html')).existsSync()) {
    stderr.writeln('Falta la demo web. Ejecuta "Actualizar demo web.cmd".');
    exitCode = 1;
    return;
  }

  final HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, demoPort);
  } on SocketException {
    stderr.writeln(
      'El puerto $demoPort no está disponible. Cierra la ventana '
      'de la demo anterior, si está abierta, y vuelve a intentarlo.',
    );
    exitCode = 1;
    return;
  }

  stdout.writeln('MAIN Asistencia: $demoUrl');
  stdout.writeln('Mantén esta ventana abierta mientras uses la demo.');
  if (Platform.isWindows && args.contains('--abrir')) {
    try {
      await Process.start('rundll32.exe', [
        'url.dll,FileProtocolHandler',
        demoUrl,
      ]);
    } on ProcessException {
      stdout.writeln('Abre $demoUrl en tu navegador.');
    }
  }

  await for (final request in server) {
    final response = request.response;
    try {
      final segments = request.uri.pathSegments.where((s) => s.isNotEmpty);
      if (segments.any(
        (s) => s == '..' || s == '.' || s.contains(RegExp(r'[/\\:]')),
      )) {
        response.statusCode = HttpStatus.forbidden;
        continue;
      }
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        continue;
      }
      final path = Uri(
        pathSegments: segments.isEmpty ? ['index.html'] : segments,
      );
      final file = File.fromUri(root.uri.resolveUri(path));
      if (!await file.exists()) {
        response.statusCode = HttpStatus.notFound;
        continue;
      }
      response.headers
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set(
          HttpHeaders.contentTypeHeader,
          mimeTypes[file.path.split('.').last] ?? 'application/octet-stream',
        );
      if (request.method == 'GET') {
        await response.addStream(file.openRead());
      }
    } on FileSystemException {
      response.statusCode = HttpStatus.notFound;
    } finally {
      await response.close();
    }
  }
}
