import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/data/models/models.dart';
import 'package:invoiceninja_flutter/utils/portal.dart';

void main() {
  group('legacyPortalUrl', () {
    // What each View Portal button opened before signed portal URLs; an
    // older server still gets exactly this.
    String before(String link, {String? clientHash}) {
      var url = link;
      if (!url.contains('?')) {
        url += '?';
      }
      if (clientHash != null) {
        url += '&client_hash=$clientHash';
      }
      return url;
    }

    const contactLink = 'https://demo.test/client/key_login/abc123';
    const invitationLink = 'https://demo.test/client/invoice/inv789';

    test('a silent link with the client hash', () {
      expect(
        legacyPortalUrl('$contactLink?silent=true', clientHash: 'h4sh'),
        'https://demo.test/client/key_login/abc123?silent=true&client_hash=h4sh',
      );
      expect(
        legacyPortalUrl('$invitationLink?silent=true', clientHash: 'h4sh'),
        before('$invitationLink?silent=true', clientHash: 'h4sh'),
      );
    });

    test('a link with no query gets one before the hash', () {
      expect(
        legacyPortalUrl(contactLink, clientHash: 'h4sh'),
        'https://demo.test/client/key_login/abc123?&client_hash=h4sh',
      );
    });

    test('no client (a vendor) adds no hash', () {
      expect(
        legacyPortalUrl('https://demo.test/vendor/key_login/v1?silent=true'),
        'https://demo.test/vendor/key_login/v1?silent=true',
      );
      expect(
        legacyPortalUrl('https://demo.test/vendor/key_login/v1'),
        'https://demo.test/vendor/key_login/v1?',
      );
    });

    test('an empty hash is still appended, as before', () {
      expect(
        legacyPortalUrl('$invitationLink?silent=true', clientHash: ''),
        'https://demo.test/client/invoice/inv789?silent=true&client_hash=',
      );
    });

    test('an empty link (no invitations) matches what was opened before', () {
      expect(legacyPortalUrl('', clientHash: 'h'), before('', clientHash: 'h'));
      expect(legacyPortalUrl(''), before(''));
    });
  });

  group('portalTemporaryUrlBody', () {
    test('a document target', () {
      expect(portalTemporaryUrlBody(entity: 'invoice', invitationKey: 'k1'), {
        'context': 'portal',
        'entity': 'invoice',
        'key': 'k1',
      });
    });

    test('a contact target', () {
      expect(portalTemporaryUrlBody(contactKey: 'c1'), {
        'context': 'portal',
        'contact_key': 'c1',
      });
    });

    test('no key', () {
      expect(portalTemporaryUrlBody(), isNull);
      expect(
        portalTemporaryUrlBody(entity: 'quote', invitationKey: ''),
        isNull,
      );
      expect(portalTemporaryUrlBody(contactKey: ''), isNull);
    });
  });

  group('entity names', () {
    test('match the server', () {
      expect(EntityType.invoice.snakeCase, 'invoice');
      expect(EntityType.quote.snakeCase, 'quote');
      expect(EntityType.credit.snakeCase, 'credit');
      expect(EntityType.recurringInvoice.snakeCase, 'recurring_invoice');
      expect(EntityType.purchaseOrder.snakeCase, 'purchase_order');
    });
  });

  group('parsePortalUrl', () {
    const url =
        'https://demo.test/client/invitation_login/abc?expires=1&signature=f0';

    test('a bare body', () {
      expect(parsePortalUrl(url), url);
    });

    test('whitespace around it', () {
      expect(parsePortalUrl('  $url\n'), url);
    });

    test('a JSON quoted string', () {
      expect(parsePortalUrl('"${url.replaceAll('/', r'\/')}"'), url);
    });

    test('anything that is not an http(s) URL', () {
      expect(parsePortalUrl(''), isNull);
      expect(parsePortalUrl('{"message":"x"}'), isNull);
      expect(parsePortalUrl('javascript:alert(1)'), isNull);
      expect(parsePortalUrl('/client/invitation_login/abc'), isNull);
      expect(parsePortalUrl('"unterminated'), isNull);
    });
  });

  group('portalErrorStatus', () {
    test('reads the status WebClient puts first', () {
      expect(
        portalErrorStatus(
          '404: Not Found • Method not supported for this route',
        ),
        404,
      );
      expect(portalErrorStatus('405: Method Not Allowed'), 405);
      expect(
        portalErrorStatus('422: The given data was invalid.\n\n • required'),
        422,
      );
    });

    test('anything else has none', () {
      expect(portalErrorStatus(Exception('offline')), isNull);
      expect(portalErrorStatus('Error: please check the server'), isNull);
      expect(portalErrorStatus(null), isNull);
    });
  });

  group('portalErrorOpensFallback', () {
    const fallback = 'https://demo.test/client/key_login/abc123?';

    bool opens(int? status, bool? supported, [String url = fallback]) =>
        portalErrorOpensFallback(
          status: status,
          supported: supported,
          fallbackUrl: url,
        );

    test('a server without the route opens the old link', () {
      expect(opens(404, null), isTrue);
      expect(opens(405, false), isTrue);
    });

    test('no HTTP answer from a server known to be old opens the old link', () {
      expect(opens(null, false), isTrue);
    });

    test('no HTTP answer from a new or unknown server is an error', () {
      expect(opens(null, true), isFalse);
      expect(opens(null, null), isFalse);
    });

    test('any other HTTP error is an error', () {
      expect(opens(422, false), isFalse);
      expect(opens(500, false), isFalse);
      expect(opens(403, null), isFalse);
    });

    test('nothing to open without a fallback URL', () {
      expect(opens(404, false, ''), isFalse);
      expect(opens(null, false, ''), isFalse);
    });
  });

  group('VendorContactEntity.portalContactKey', () {
    String keyOf(String link) =>
        VendorContactEntity().rebuild((b) => b..link = link).portalContactKey;

    test('the app domain', () {
      expect(
        keyOf('https://invoicing.co/vendor/key_login/AbC123xyz'),
        'AbC123xyz',
      );
    });

    test('a portal domain', () {
      expect(keyOf('https://billing.acme.test/vendor/key_login/k3y'), 'k3y');
    });

    test('a sub-path APP_URL', () {
      expect(
        keyOf('https://acme.test/ninja/public/vendor/key_login/k3y'),
        'k3y',
      );
    });

    test('a trailing slash', () {
      expect(keyOf('https://acme.test//vendor/key_login/k3y/'), 'k3y');
    });

    test('junk', () {
      expect(keyOf('https://acme.test/vendor/key_login/'), '');
      expect(keyOf('https://acme.test/vendor/key_login/k3y/extra'), '');
      expect(keyOf('https://acme.test/client/key_login/k3y'), '');
      expect(keyOf('not a link'), '');
    });

    test('empty', () {
      expect(keyOf(''), '');
    });
  });
}
