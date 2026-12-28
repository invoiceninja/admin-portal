import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/utils/turnstile.dart';
import 'package:invoiceninja_flutter/utils/turnstile_strings.dart';

const _hosted = 'https://invoicing.co/api/v1';

Future<String> _get(int port, String target, {String method = 'GET'}) async {
  final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
  socket.write(
    '$method $target HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: close\r\n\r\n',
  );
  await socket.flush();
  final answer = await utf8.decoder.bind(socket).join();
  socket.destroy();
  return answer;
}

void main() {
  test('only the hosted service is sent a token', () {
    expect(usesTurnstile(_hosted), isTrue);
    expect(usesTurnstile('https://staging.invoicing.co/api/v1'), isTrue);
    expect(usesTurnstile('https://ninja.example.com/api/v1'), isFalse);
    expect(usesTurnstile('https://notinvoicing.co/api/v1'), isFalse);
    expect(usesTurnstile('https://invoicing.co.example.com'), isFalse);
    expect(usesTurnstile(''), isFalse);
  });

  test('a refusal is known by its key, whatever its words', () {
    String body(String key) => json.encode({
      'message': 'Please update the app',
      'errors': {
        key: ['Please update the app'],
      },
    });
    expect(TurnstileRefused.isRefusal(422, body('cf-turnstile')), isTrue);
    expect(TurnstileRefused.isRefusal(422, body('email')), isFalse);
    expect(TurnstileRefused.isRefusal(400, body('cf-turnstile')), isFalse);
    expect(TurnstileRefused.isRefusal(422, '<html>'), isFalse);
    expect(TurnstileRefused.isRefusal(422, '{"errors":[]}'), isFalse);
    expect(TurnstileRefused.isRefusal(422, '[]'), isFalse);
  });

  group('sendWithTurnstile', () {
    late List<Map<String, String>> sent;
    late List<Object> refusals;
    setUp(() {
      sent = [];
      refusals = [];
    });

    Future<String> run({
      String url = _hosted,
      String? inApp,
      String? inBrowser,
      void Function()? onBrowser,
    }) => sendWithTurnstile<String>(
      url,
      (fields) async {
        sent.add(fields);
        if (refusals.isNotEmpty) {
          throw refusals.removeAt(0);
        }
        return 'ok';
      },
      inApp: () async => inApp,
      inBrowser: () async {
        onBrowser?.call();
        return inBrowser;
      },
    );

    test('the token goes under both names', () async {
      expect(await run(inApp: 't'), 'ok');
      expect(sent, [
        {'cf-turnstile': 't', 'cf-turnstile-response': 't'},
      ]);
    });

    test('a self-hosted server is asked at once, with none', () async {
      expect(await run(url: 'https://ninja.example.com', inApp: 't'), 'ok');
      expect(sent, [const <String, String>{}]);
    });

    test('a check that could not run stops nothing', () async {
      var asked = false;
      expect(await run(onBrowser: () => asked = true), 'ok');
      expect(sent, [const <String, String>{}]);
      expect(asked, isFalse);
    });

    test('refused for want of a token, the browser is asked', () async {
      refusals.add(const TurnstileRefused('no'));
      expect(await run(inBrowser: 'b'), 'ok');
      expect(sent.map((f) => f['cf-turnstile']), [null, 'b']);
    });

    test('the message is a string, as every other request throws', () async {
      refusals.addAll(const [TurnstileRefused('no'), TurnstileRefused('bad')]);
      await expectLater(run(inBrowser: 'b'), throwsA('bad'));
      refusals.add(const TurnstileRefused('no'));
      await expectLater(run(), throwsA('no'));
      refusals.add(const TurnstileRefused('spent'));
      await expectLater(run(inApp: 't'), throwsA('spent'));
      refusals.add('422: wrong password');
      await expectLater(run(inApp: 't'), throwsA('422: wrong password'));
    });
  });

  test('the listener takes the token with its state, no other', () async {
    final listener = await TurnstileListener.start('Done <b>now</b>');
    addTearDown(listener.close);
    final state = listener.state;
    for (final (target, method) in [
      ('/?state=other&token=bad', 'GET'),
      ('/?state=$state', 'GET'),
      ('/x?state=$state&token=bad', 'GET'),
      ('/?state=$state&token=bad', 'POST'),
      ('/?state=$state&token=${'a' * 2049}', 'GET'),
    ]) {
      expect(
        await _get(listener.port, target, method: method),
        startsWith('HTTP/1.1 404'),
      );
    }
    final page = await _get(listener.port, '/?state=$state&token=good');
    expect(page, contains('Done &lt;b&gt;now'));
    expect(await listener.token, 'good');
  });

  test('every language has all five strings', () {
    for (final entry in kTurnstileStrings.entries) {
      expect(entry.value, hasLength(5), reason: entry.key);
      expect(entry.value.every((s) => s.isNotEmpty), isTrue);
    }
  });
}
