// Dart imports:
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Package imports:
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

// Project imports:
import 'package:invoiceninja_flutter/.env.dart';
import 'package:invoiceninja_flutter/main_app.dart';
import 'package:invoiceninja_flutter/utils/localization.dart';
import 'package:invoiceninja_flutter/utils/platforms.dart';
import 'package:invoiceninja_flutter/utils/turnstile_strings.dart';

/// Cloudflare's Turnstile for the hosted service's login, password reset and
/// texted two-factor code, which the server guards against bots.
///
/// The page is the new app's: its site key only runs on that host.
const kTurnstilePage = 'https://admin.invoicing.co/turnstile.html';

/// The server refused a request over its token: none was sent, or a bad one.
/// Thrown by WebClient and turned into its message by [sendWithTurnstile].
class TurnstileRefused implements Exception {
  const TurnstileRefused(this.message);

  final String message;

  /// Whether this answer is about the token: signup's 422 is keyed by it.
  static bool isRefusal(int statusCode, String body) {
    if (statusCode != 422) {
      return false;
    }
    try {
      final errors = (json.decode(body) as Map)['errors'];
      return errors is Map &&
          (errors.containsKey('cf-turnstile') ||
              errors.containsKey('cf-turnstile-response'));
    } catch (_) {
      return false;
    }
  }

  @override
  String toString() => message;
}

/// Only the hosted service checks a token; a self-hosted server's users never
/// ask Cloudflare for one.
bool usesTurnstile(String url) {
  if (kIsWeb || Config.DEMO_MODE) {
    return false;
  }
  final host = Uri.tryParse(url)?.host ?? '';
  return host == 'invoicing.co' || host.endsWith('.invoicing.co');
}

/// Runs [send] with the fields to add to its body. The app never stops for want
/// of a token: the server is the gate, and [send] runs without one when the
/// check could not. On Windows and Linux, which have no web view, the check
/// runs in the browser, once the server has refused a request for it.
Future<T> sendWithTurnstile<T>(
  String url,
  Future<T> Function(Map<String, String> fields) send, {
  @visibleForTesting Future<String?> Function()? inApp,
  @visibleForTesting Future<String?> Function()? inBrowser,
}) async {
  if (!usesTurnstile(url)) {
    return send(const {});
  }

  final hasWebView = isMobileOS() || isMacOS();
  final token = await (inApp ?? (hasWebView ? _checkInApp : _noCheck))();
  try {
    return await send(turnstileFields(token));
  } on TurnstileRefused catch (error) {
    if (token != null) {
      throw error.message;
    }
    final check = inBrowser ?? (hasWebView ? _noCheck : _checkInBrowser);
    final fromBrowser = await check();
    if (fromBrowser == null) {
      throw error.message;
    }
    try {
      return await send(turnstileFields(fromBrowser));
    } on TurnstileRefused catch (error) {
      throw error.message;
    }
  }
}

/// The server reads `cf-turnstile`; the other is Cloudflare's own name for it.
Map<String, String> turnstileFields(String? token) => (token ?? '').isEmpty
    ? const {}
    : {'cf-turnstile': token!, 'cf-turnstile-response': token};

Future<String?> _noCheck() async => null;

String _text(BuildContext context, int index) {
  final locale = AppLocalization.of(context)?.locale.toString() ?? 'en';
  final strings =
      kTurnstileStrings[locale] ??
      kTurnstileStrings[locale.split('_').first] ??
      kTurnstileStrings['en']!;
  return strings[index];
}

bool _isDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

/// Runs the check over the current screen, out of sight unless Cloudflare asks
/// the person something. Null when it could not run.
Future<String?> _checkInApp() async {
  final overlay = navigatorKey.currentState?.overlay;
  if (overlay == null) {
    return null;
  }
  final answer = Completer<String?>();
  final entry = OverlayEntry(
    builder: (_) => _TurnstileCheck(
      onDone: (token) {
        if (!answer.isCompleted) {
          answer.complete(token);
        }
      },
    ),
  );
  overlay.insert(entry);
  try {
    return await answer.future;
  } finally {
    entry.remove();
  }
}

class _TurnstileCheck extends StatefulWidget {
  const _TurnstileCheck({required this.onDone});

  final void Function(String? token) onDone;

  @override
  State<_TurnstileCheck> createState() => _TurnstileCheckState();
}

class _TurnstileCheckState extends State<_TurnstileCheck> {
  WebViewController? _controller;
  bool _asking = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer == null) {
      // The page loads only now, and the first web view of a run is slow.
      _timer = Timer(const Duration(seconds: 20), () => widget.onDone(null));
      _start();
    }
  }

  void _start() {
    try {
      final controller = WebViewController();
      controller
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..addJavaScriptChannel(
          'Turnstile',
          onMessageReceived: (message) => _onMessage(message.message),
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (error) {
              if (error.isForMainFrame ?? true) {
                widget.onDone(null);
              }
            },
          ),
        );
      // Not on macOS, whose web view cannot.
      if (isMobileOS()) {
        controller.setBackgroundColor(Colors.transparent);
      }
      controller
          .loadRequest(
            Uri.parse(kTurnstilePage).replace(
              queryParameters: {
                'theme': _isDark(context) ? 'dark' : 'light',
                'lang': Localizations.localeOf(context).toLanguageTag(),
              },
            ),
          )
          .catchError((Object error) => widget.onDone(null));
      _controller = controller;
    } catch (error) {
      print('## Turnstile could not start: $error');
      // Not during the build that is asking.
      scheduleMicrotask(() => widget.onDone(null));
    }
  }

  void _onMessage(String message) {
    if (!mounted) {
      return;
    }
    if (message.startsWith('token:')) {
      widget.onDone(message.substring(6));
    } else if (message.startsWith('error:')) {
      print('## Turnstile failed: $message');
      widget.onDone(null);
    } else if (message == 'interactive' && !_asking) {
      _timer?.cancel();
      _timer = Timer(const Duration(minutes: 2), () => widget.onDone(null));
      setState(() => _asking = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const SizedBox.shrink();
    }
    // One place in the tree whether shown or not, so the page is never loaded
    // again. Out of sight it still has a size: a web view of none may run
    // nothing.
    return Stack(
      children: [
        if (_asking)
          const ModalBarrier(dismissible: false, color: Colors.black54),
        Align(
          key: const ValueKey('turnstile'),
          alignment: _asking ? Alignment.center : Alignment.bottomCenter,
          child: IgnorePointer(
            ignoring: !_asking,
            child: Opacity(
              opacity: _asking ? 1 : 0,
              child: Material(
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_asking) const SizedBox(height: 16),
                    // Cloudflare's box is 300 x 65.
                    SizedBox(
                      key: const ValueKey('turnstile_view'),
                      width: 316,
                      height: _asking ? 72 : 1,
                      child: WebViewWidget(controller: controller),
                    ),
                    if (_asking)
                      TextButton(
                        onPressed: () => widget.onDone(null),
                        child: Text(
                          (AppLocalization.of(context)?.cancel ?? 'Cancel')
                              .toUpperCase(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Offers the check in the browser. The token comes back over the loopback
/// address: neither Windows nor Linux gives this app a link to be opened by.
Future<String?> _checkInBrowser() async {
  final context = navigatorKey.currentContext;
  if (context == null) {
    return null;
  }
  final done = _text(context, 3);
  final TurnstileListener listener;
  try {
    listener = await TurnstileListener.start(done);
  } catch (error) {
    print('## Turnstile has no port: $error');
    return null;
  }
  try {
    return await showDialog<String>(
      context: navigatorKey.currentContext!,
      barrierDismissible: false,
      builder: (_) => _BrowserCheckDialog(listener: listener),
    );
  } finally {
    // Not at once: the browser may still be reading its last page.
    Timer(const Duration(seconds: 2), listener.close);
  }
}

/// Listens on this computer alone, at a port the system picks, for the one
/// request that carries the [state] only this check knows.
class TurnstileListener {
  TurnstileListener._(this._server, this.state, this._done) {
    _server.listen(
      _answer,
      onError: (Object error) => print('## Turnstile listener: $error'),
    );
  }

  static Future<TurnstileListener> start(String done) async {
    final random = Random.secure();
    final state = base64Url
        .encode([for (var i = 0; i < 24; i++) random.nextInt(256)])
        .replaceAll('=', '');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    return TurnstileListener._(server, state, done);
  }

  /// Cloudflare's longest token.
  static const _maxToken = 2048;

  final HttpServer _server;
  final String state;
  final String _done;
  final _token = Completer<String>();

  int get port => _server.port;
  Future<String> get token => _token.future;

  Future<void> _answer(HttpRequest request) async {
    final query = request.uri.queryParameters;
    final token = query['token'] ?? '';
    final ours =
        request.method == 'GET' &&
        request.uri.path == '/' &&
        query['state'] == state &&
        token.isNotEmpty &&
        token.length <= _maxToken;
    try {
      final response = request.response;
      response.headers
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..set('Referrer-Policy', 'no-referrer')
        ..contentType = ContentType.html;
      if (ours) {
        response.write(
          '<!doctype html><html dir="auto"><head><meta charset="utf-8">'
          '<title>Invoice Ninja</title></head>'
          '<body style="font:16px system-ui,sans-serif;text-align:center;'
          'padding:20vh 24px 0"><p>${const HtmlEscape().convert(_done)}</p>'
          '<script>history.replaceState(null,"","/")</script></body></html>',
        );
      } else {
        response.statusCode = HttpStatus.notFound;
      }
      await response.close();
    } catch (error) {
      print('## Turnstile answer: $error');
    }
    if (ours && !_token.isCompleted) {
      _token.complete(token);
    }
  }

  Future<void> close() => _server.close(force: true);
}

class _BrowserCheckDialog extends StatefulWidget {
  const _BrowserCheckDialog({required this.listener});

  final TurnstileListener listener;

  @override
  State<_BrowserCheckDialog> createState() => _BrowserCheckDialogState();
}

class _BrowserCheckDialogState extends State<_BrowserCheckDialog> {
  @override
  void initState() {
    super.initState();
    widget.listener.token.then((token) {
      if (mounted) {
        Navigator.of(context).pop(token);
      }
    });
  }

  void _open() {
    launchUrl(
      Uri.parse(kTurnstilePage).replace(
        queryParameters: {
          'port': '${widget.listener.port}',
          'state': widget.listener.state,
          'theme': _isDark(context) ? 'dark' : 'light',
          'lang': Localizations.localeOf(context).toLanguageTag(),
        },
      ),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_text(context, 0)),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Text(_text(context, 2)),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          (AppLocalization.of(context)?.cancel ?? 'Cancel').toUpperCase(),
        ),
      ),
      TextButton(
        autofocus: true,
        onPressed: _open,
        child: Text(_text(context, 4).toUpperCase()),
      ),
    ],
  );
}
