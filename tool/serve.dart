// Tiny static server for the built Flutter web app.
//
// Usage:
//   dart run tool/serve.dart [directory=build/web] [port=8765]
//
// It intentionally serves only localhost. Paths are normalized beneath the
// chosen root and unknown extension-less routes fall back to index.html.
import 'dart:io';

const _mime = <String, String>{
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json',
  '.txt': 'text/plain; charset=utf-8',
};

Future<void> main(List<String> args) async {
  var root = Directory(args.isNotEmpty ? args[0] : 'build/web').absolute;
  final port = args.length > 1 ? int.parse(args[1]) : 8765;
  if (!await root.exists()) {
    stderr.writeln('静态目录不存在：${root.path}\n请先运行 flutter build web --release');
    exitCode = 1;
    return;
  }
  // Guard against serving the source `web/` folder (it has index.html and icons
  // but no compiled flutter_bootstrap.js, so the page would hang on the splash).
  if (!await File('${root.path}/flutter_bootstrap.js').exists()) {
    final segments = root.uri.pathSegments.where((s) => s.isNotEmpty).toList();
    final looksLikeProjectWeb = segments.isNotEmpty && segments.last == 'web';
    final candidates = [
      Directory('${root.path}/build/web'),
      if (looksLikeProjectWeb) Directory('${root.parent.path}/build/web'),
    ];
    Directory? built;
    for (final candidate in candidates) {
      if (await File('${candidate.path}/flutter_bootstrap.js').exists()) {
        built = candidate;
        break;
      }
    }
    if (built == null) {
      stderr.writeln('目录不是已构建的 Flutter Web 产物（缺少 flutter_bootstrap.js）：${root.path}');
      stderr.writeln('请先运行 flutter build web --release --no-web-resources-cdn，或使用发布包里的 web 目录。');
      exitCode = 1;
      return;
    }
    stdout.writeln('提示：${root.path} 是源码目录，已自动改用编译产物：${built.path}');
    root = built.absolute;
  }
  final rootPath = root.path.replaceAll('\\', '/');
  HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  } on SocketException {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  }
  final url = 'http://127.0.0.1:${server.port}';
  stdout.writeln('本草经纬已启动：$url');
  stdout.writeln('按 Ctrl+C 停止。数据保存在你的浏览器本地存储中。');
  if (args.contains('--open')) {
    try {
      if (Platform.isWindows) {
        await Process.start('cmd', ['/c', 'start', '', '$url/'], mode: ProcessStartMode.detached);
      } else if (Platform.isMacOS) {
        await Process.start('open', [url], mode: ProcessStartMode.detached);
      } else {
        await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
      }
    } catch (error) {
      stdout.writeln('请手动在浏览器打开：$url/（自动打开失败：$error）');
    }
  }

  await for (final request in server) {
    try {
      await _handle(request, root, rootPath);
    } catch (error) {
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.write('Internal error: $error');
      await request.response.close();
    }
  }
}

Future<void> _handle(HttpRequest request, Directory root, String rootPath) async {
  if (request.method != 'GET' && request.method != 'HEAD') {
    request.response.statusCode = HttpStatus.methodNotAllowed;
    await request.response.close();
    return;
  }
  var relative = Uri.decodeComponent(request.uri.path);
  if (relative == '/' || relative.isEmpty) relative = '/index.html';
  final segments = <String>[];
  for (final s in relative.split('/')) {
    if (s.isEmpty || s == '.') continue;
    if (s == '..' || s.contains('\\') || s.contains(':')) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    segments.add(s);
  }
  var file = File('$rootPath/${segments.join('/')}');
  if (!await file.exists()) {
    final looksLikeAsset = segments.isNotEmpty && segments.last.contains('.');
    if (looksLikeAsset) {
      request.response.statusCode = HttpStatus.notFound;
      request.response.write('Not found: $relative');
      await request.response.close();
      return;
    }
    file = File('$rootPath/index.html');
  }
  final ext = file.path.contains('.') ? '.${file.path.split('.').last.toLowerCase()}' : '';
  request.response.headers.set(HttpHeaders.contentTypeHeader, _mime[ext] ?? 'application/octet-stream');
  request.response.headers.set(HttpHeaders.cacheControlHeader, ext == '.html' ? 'no-cache' : 'public, max-age=3600');
  request.response.headers.set('X-Content-Type-Options', 'nosniff');
  request.response.contentLength = await file.length();
  if (request.method == 'HEAD') {
    await request.response.close();
    return;
  }
  await file.openRead().pipe(request.response);
}
