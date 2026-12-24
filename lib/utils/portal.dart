// Dart imports:
import 'dart:async';
import 'dart:convert';

// Flutter imports:
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_redux/flutter_redux.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

// Project imports:
import 'package:invoiceninja_flutter/.env.dart';
import 'package:invoiceninja_flutter/data/web_client.dart';
import 'package:invoiceninja_flutter/main_app.dart';
import 'package:invoiceninja_flutter/redux/app/app_state.dart';
import 'package:invoiceninja_flutter/utils/dialogs.dart';
import 'package:invoiceninja_flutter/utils/localization.dart';
import 'package:invoiceninja_flutter/utils/web_stub.dart'
    if (dart.library.html) 'package:invoiceninja_flutter/utils/web.dart';

/// How long the signed-URL request may take before the tap gives up. The
/// client's own timeout for a raw response is ten minutes.
const Duration kPortalUrlTimeout = Duration(seconds: 15);

/// Set while a View Portal request is running, so a second tap does nothing.
bool _isOpeningPortal = false;

/// The support probe's answer per API URL, for the session. Only a definite
/// answer is kept, an unknown one is asked again next time.
final Map<String, bool> _portalSupportByUrl = {};
final Map<String, Future<bool?>> _portalProbesByUrl = {};

/// The URL the app opened before signed portal URLs existed: [link] with a
/// `?` added when it has none and, when [clientHash] is given, the
/// `&client_hash=` parameter. It is only opened when the server has no
/// `temporary_url` route (an older server), so it has to stay exactly what
/// each button opened before.
String legacyPortalUrl(String link, {String? clientHash}) {
  var url = link;

  if (!url.contains('?')) {
    url += '?';
  }

  if (clientHash != null) {
    url += '&client_hash=$clientHash';
  }

  return url;
}

/// The `temporary_url` request body for a document ([entity] and
/// [invitationKey]) or a contact's dashboard ([contactKey]), or null when
/// there is no key to ask with.
Map<String, String>? portalTemporaryUrlBody({
  String? entity,
  String? invitationKey,
  String? contactKey,
}) {
  if ((entity ?? '').isNotEmpty && (invitationKey ?? '').isNotEmpty) {
    return {'context': 'portal', 'entity': entity!, 'key': invitationKey!};
  }

  if ((contactKey ?? '').isNotEmpty) {
    return {'context': 'portal', 'contact_key': contactKey!};
  }

  return null;
}

/// The signed URL in a `temporary_url` response body, or null when the body
/// is not an http(s) URL. The server answers with the bare URL; a JSON
/// quoted string is accepted too.
String? parsePortalUrl(String body) {
  var url = body.trim();

  if (url.length >= 2 && url.startsWith('"') && url.endsWith('"')) {
    try {
      final dynamic decoded = json.decode(url);
      if (decoded is String) {
        url = decoded.trim();
      }
    } catch (_) {
      return null;
    }
  }

  final uri = Uri.tryParse(url);
  if (uri == null ||
      !(uri.scheme == 'http' || uri.scheme == 'https') ||
      uri.host.isEmpty) {
    return null;
  }

  return url;
}

/// The HTTP status of an error thrown by [WebClient], which throws strings
/// that start with `'<status>: '`, or null for anything else (a network
/// error, a timeout).
int? portalErrorStatus(Object? error) {
  if (error is! String) {
    return null;
  }

  final match = RegExp(r'^(\d{3}): ').firstMatch(error);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Whether a status means the server has no `temporary_url` route.
bool _isUnsupported(int? status) => status == 404 || status == 405;

/// Whether a failed `temporary_url` request opens [fallbackUrl] instead of an
/// error: the server has no route ([status] 404 or 405), or the request never
/// got an HTTP answer (a timeout, the network, a proxy page) from a server
/// already known to be old ([supported] false). An old server must never end
/// up opening nothing.
bool portalErrorOpensFallback({
  required int? status,
  required bool? supported,
  required String fallbackUrl,
}) {
  if (fallbackUrl.isEmpty) {
    return false;
  }

  if (_isUnsupported(status)) {
    return true;
  }

  return status == null && supported == false;
}

/// Opens the portal as the contact: asks the server for a short-lived signed
/// sign-in URL for a document ([entity] + [invitationKey]) or a contact's
/// dashboard ([contactKey]) and opens it. A server without the route answers
/// 404 (or 405), and then [fallbackUrl], the URL this button opened before,
/// is opened instead. So is a tap with no key, or one in the demo.
Future<void> viewPortalAsContact(
  BuildContext context, {
  String? entity,
  String? invitationKey,
  String? contactKey,
  required String fallbackUrl,
}) async {
  if (_isOpeningPortal) {
    return;
  }

  final body = portalTemporaryUrlBody(
    entity: entity,
    invitationKey: invitationKey,
    contactKey: contactKey,
  );

  if (Config.DEMO_MODE || body == null) {
    _launchFallback(fallbackUrl);
    return;
  }

  final store = StoreProvider.of<AppState>(context);
  final credentials = store.state.credentials;
  final companyId = store.state.company.id;
  final localization = AppLocalization.of(context)!;

  void Function(String? url)? pendingWindow;

  try {
    _isOpeningPortal = true;

    // A browser only opens a window from the tap itself, so the tab is opened
    // now, before the request, and sent to the URL when it is known.
    pendingWindow = kIsWeb ? WebUtils.openBlankWindow() : null;

    final dynamic response = await WebClient()
        .post(
          '${credentials.url}/one_time_token/temporary_url',
          credentials.token,
          data: json.encode(body),
          rawResponse: true,
        )
        .timeout(kPortalUrlTimeout);

    _portalSupportByUrl[credentials.url] = true;

    if (store.state.company.id != companyId) {
      pendingWindow?.call(null);
      return;
    }

    final url = parsePortalUrl((response as http.Response).body);
    if (url == null) {
      pendingWindow?.call(null);
      showErrorDialog(message: localization.portalOpenFailed);
      return;
    }

    _openPortalUrl(url, pendingWindow, external: true);
  } catch (error) {
    final status = portalErrorStatus(error);

    if (_isUnsupported(status)) {
      _portalSupportByUrl[credentials.url] = false;
    }

    if (portalErrorOpensFallback(
      status: status,
      supported: _portalSupportByUrl[credentials.url],
      fallbackUrl: fallbackUrl,
    )) {
      if (store.state.company.id != companyId) {
        pendingWindow?.call(null);
        return;
      }

      _openPortalUrl(fallbackUrl, pendingWindow, external: false);
      return;
    }

    if (_isUnsupported(status)) {
      // No fallback URL to open.
      pendingWindow?.call(null);
      return;
    }

    pendingWindow?.call(null);
    // WebClient throws a string for an HTTP error (the server's message and
    // any field errors); anything else is the network or the timeout.
    showErrorDialog(
      message: error is String ? error : localization.portalUnreachable,
    );
  } finally {
    _isOpeningPortal = false;
  }
}

/// Opens [fallbackUrl] the way the buttons did before this change.
void _launchFallback(String fallbackUrl) {
  if (fallbackUrl.isEmpty) {
    return;
  }

  launchUrl(Uri.parse(fallbackUrl));
}

void _openPortalUrl(
  String url,
  void Function(String? url)? pendingWindow, {
  required bool external,
}) {
  if (!kIsWeb) {
    launchUrl(
      Uri.parse(url),
      mode: external
          ? LaunchMode.externalApplication
          : LaunchMode.platformDefault,
    );
    return;
  }

  if (pendingWindow != null) {
    pendingWindow(url);
    return;
  }

  // The browser blocked the tab, so the user opens it with a fresh tap.
  final context = navigatorKey.currentContext;
  if (context == null) {
    return;
  }

  final localization = AppLocalization.of(context)!;
  showMessageDialog(
    message: localization.portalReady,
    secondaryActions: [
      TextButton(
        child: Text(localization.open.toUpperCase()),
        onPressed: () {
          Navigator.of(navigatorKey.currentContext!).pop();
          launchUrl(Uri.parse(url));
        },
      ),
    ],
  );
}

/// Whether the server enforces the portal link settings: it has the
/// `temporary_url` route. Asked once per server for the session with a
/// request that only validates (`{context: portal}`): a server with the route
/// answers 422, one without it 404. True, false, or null when the answer is
/// unknown (offline, the demo, another error). Never throws.
Future<bool?> portalAccessSupported(AppState state) {
  final credentials = state.credentials;
  final url = credentials.url;

  if (Config.DEMO_MODE || url.isEmpty) {
    return Future<bool?>.value(null);
  }

  if (_portalSupportByUrl.containsKey(url)) {
    return Future<bool?>.value(_portalSupportByUrl[url]);
  }

  return _portalProbesByUrl[url] ??= _probePortalAccess(
    url,
    credentials.token,
  ).whenComplete(() => _portalProbesByUrl.remove(url));
}

Future<bool?> _probePortalAccess(String url, String token) async {
  try {
    await WebClient()
        .post(
          '$url/one_time_token/temporary_url',
          token,
          data: json.encode({'context': 'portal'}),
          rawResponse: true,
        )
        .timeout(kPortalUrlTimeout);
    // A 2xx to a request with no target is not expected, but the route is
    // there.
    _portalSupportByUrl[url] = true;
    return true;
  } catch (error) {
    final status = portalErrorStatus(error);

    if (status == 422) {
      _portalSupportByUrl[url] = true;
      return true;
    } else if (_isUnsupported(status)) {
      _portalSupportByUrl[url] = false;
      return false;
    }

    return null;
  }
}
