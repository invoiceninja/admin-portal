import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/data/models/client_model.dart';
import 'package:invoiceninja_flutter/data/models/company_model.dart';
import 'package:invoiceninja_flutter/data/models/group_model.dart';
import 'package:invoiceninja_flutter/data/models/serializers.dart';
import 'package:invoiceninja_flutter/data/models/settings_model.dart';
import 'package:invoiceninja_flutter/data/repositories/client_repository.dart';
import 'package:invoiceninja_flutter/data/repositories/group_repository.dart';
import 'package:invoiceninja_flutter/data/repositories/settings_repository.dart';
import 'package:invoiceninja_flutter/data/web_client.dart';
import 'package:invoiceninja_flutter/redux/app/app_state.dart';

const _mask = '**********';

/// Keeps the settings it was sent, and answers with [answer]
class _WebClient extends WebClient {
  _WebClient(this.answer);

  final Object? answer;
  Map<String, dynamic>? settings;

  dynamic _send(dynamic data) {
    settings = json.decode(data)['settings'];
    return json.decode(json.encode({'data': answer}));
  }

  @override
  Future<dynamic> put(
    String url,
    String? token, {
    dynamic data,
    dynamic multipartFile,
    String? password,
    String? idToken,
  }) async => _send(data);

  @override
  Future<dynamic> post(
    String url,
    String? token, {
    dynamic data,
    dynamic multipartFiles,
    String? secret,
    String? password,
    String? idToken,
    bool rawResponse = false,
  }) async => _send(data);
}

void main() {
  final credentials = Credentials(
    url: 'https://example.com/api/v1',
    token: 't',
  );
  final masked = CompanyEntity().settings.rebuild(
    (b) => b
      ..emailFromName = 'Name'
      ..postmarkSecret = _mask
      ..mailgunSecret = _mask
      ..brevoSecret = _mask
      ..sesSecretKey = _mask
      ..sesAccessKey = _mask,
  );
  final typed = masked.rebuild((b) => b..postmarkSecret = 'typed');

  Future<Map<String, dynamic>> saveGroup(
    SettingsEntity settings, {
    String? id = 'g1',
  }) async {
    final group = GroupEntity(
      id: id,
    ).rebuild((b) => b..settings.replace(settings));
    final client = _WebClient(
      serializers.serializeWith(GroupEntity.serializer, group),
    );
    await GroupRepository(webClient: client).saveData(credentials, group);
    return client.settings!;
  }

  Future<Map<String, dynamic>> saveClient(
    SettingsEntity settings, {
    String? id = 'c1',
  }) async {
    final entity = ClientEntity(
      id: id,
    ).rebuild((b) => b..settings.replace(settings));
    final client = _WebClient(
      serializers.serializeWith(ClientEntity.serializer, entity),
    );
    await ClientRepository(webClient: client).saveData(credentials, entity);
    return client.settings!;
  }

  void expectNoMask(Map<String, dynamic> sent) {
    expect(sent.values, isNot(contains(_mask)));
    expect(sent['email_from_name'], 'Name');
  }

  test('a group is never sent a masked value', () async {
    expectNoMask(await saveGroup(masked));
    expectNoMask(await saveGroup(masked, id: null));
    expect((await saveGroup(typed))['postmark_secret'], 'typed');
  });

  test('a client is never sent a masked value', () async {
    expectNoMask(await saveClient(masked));
    expectNoMask(await saveClient(masked, id: null));
    expect((await saveClient(typed))['postmark_secret'], 'typed');
  });

  test('the company sends the masks back as they came', () async {
    final company = CompanyEntity().rebuild(
      (b) => b
        ..id = 'c1'
        ..settings.replace(masked),
    );
    final client = _WebClient(
      serializers.serializeWith(CompanyEntity.serializer, company),
    );
    await SettingsRepository(
      webClient: client,
    ).saveCompany(credentials, company);

    for (final field in [
      'postmark_secret',
      'mailgun_secret',
      'brevo_secret',
      'ses_secret_key',
      'ses_access_key',
    ]) {
      expect(client.settings![field], _mask, reason: field);
    }
  });
}
