import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/constants.dart';
import 'package:invoiceninja_flutter/data/models/company_gateway_model.dart';
import 'package:invoiceninja_flutter/data/models/serializers.dart';
import 'package:invoiceninja_flutter/data/repositories/company_gateway_repository.dart';
import 'package:invoiceninja_flutter/data/web_client.dart';
import 'package:invoiceninja_flutter/redux/app/app_state.dart';
import 'package:invoiceninja_flutter/redux/company_gateway/company_gateway_actions.dart';
import 'package:invoiceninja_flutter/redux/company_gateway/company_gateway_reducer.dart';

CompanyGatewayEntity _gateway(
  String config, {
  String? id = 'gw1',
  String gatewayId = kGatewayStripe,
}) => CompanyGatewayEntity(id: id).rebuild(
  (b) => b
    ..gatewayId = gatewayId
    ..label = 'Label'
    ..config = config,
);

class _WebClient extends WebClient {
  _WebClient(this.answer);

  final CompanyGatewayEntity answer;
  Map<String, dynamic>? sent;
  String? url;
  String? password;

  dynamic get _response => json.decode(
    json.encode({
      'data': serializers.serializeWith(
        CompanyGatewayEntity.serializer,
        answer,
      ),
    }),
  );

  @override
  Future<dynamic> get(
    String url,
    String? token, {
    bool rawResponse = false,
    String? password,
    String? idToken,
  }) async {
    this.url = url;
    this.password = password;
    return _response;
  }

  @override
  Future<dynamic> put(
    String url,
    String? token, {
    dynamic data,
    dynamic multipartFile,
    String? password,
    String? idToken,
  }) async {
    sent = json.decode(data);
    return _response;
  }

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
  }) async {
    sent = json.decode(data);
    return _response;
  }
}

void main() {
  final credentials = Credentials(
    url: 'https://example.com/api/v1',
    token: 't',
  );

  Future<Map<String, dynamic>> save(CompanyGatewayEntity gateway) async {
    final client = _WebClient(gateway);
    await CompanyGatewayRepository(
      webClient: client,
    ).saveData(credentials, gateway);
    return client.sent!;
  }

  test('a saved gateway with a blank config has it withheld', () {
    for (final config in ['', '{}', '[]', ' {} ']) {
      expect(_gateway(config).isConfigWithheld, isTrue, reason: config);
      expect(_gateway(config, id: null).isConfigWithheld, isFalse);
    }
    expect(_gateway('{"apiKey":""}').isConfigWithheld, isFalse);
  });

  test('an update leaves a withheld config out', () async {
    for (final config in ['', '{}', '[]']) {
      final sent = await save(_gateway(config));
      expect(sent.containsKey('config'), isFalse, reason: config);
      expect(sent['label'], 'Label');
    }
  });

  test('an update sends a config which is known', () async {
    expect(
      (await save(_gateway('{"apiKey":"a"}')))['config'],
      '{"apiKey":"a"}',
    );
  });

  test('a create always sends the config', () async {
    expect((await save(_gateway('{}', id: null)))['config'], '{}');
  });

  test('clearing every field is still sent', () async {
    final gateway = _gateway(
      '{"apiKey":"a","secret":"b"}',
    ).updateConfig('apiKey', '').updateConfig('secret', '');

    expect(gateway.isConfigWithheld, isFalse);
    expect(json.decode((await save(gateway))['config']), {'secret': ''});
    expect(
      _gateway('{"apiKey":"a"}', id: null).updateConfig('apiKey', '').config,
      '{}',
    );
  });

  test('loadConfig asks the edit route, with the password if any', () async {
    final client = _WebClient(_gateway('{"apiKey":"a"}'));
    final config = await CompanyGatewayRepository(
      webClient: client,
    ).loadConfig(credentials, 'gw1', password: 'pw');

    expect(config, '{"apiKey":"a"}');
    expect(client.url, 'https://example.com/api/v1/company_gateways/gw1/edit');
    expect(client.password, 'pw');
  });

  test('a withheld config is not a disconnected account', () {
    bool isConnected(String config) =>
        _gateway(config, gatewayId: kGatewayStripeConnect).isConnected;

    expect(isConnected('{}'), isTrue);
    expect(isConnected('{"account_id":"acct_1"}'), isTrue);
    expect(isConnected('{"account_id":""}'), isFalse);
  });

  test('a custom gateway falls back to its label', () {
    String name(String config) =>
        _gateway(config, gatewayId: kGatewayCustom).listDisplayName;

    expect(name('{"name":"Bank"}'), 'Bank');
    expect(name('{}'), 'Label');
    expect(name(''), 'Label');
  });

  test('a loaded config joins the form without reading as a change', () {
    final loaded = LoadCompanyGatewayConfigSuccess(
      companyGatewayId: 'gw1',
      config: '{"apiKey":"a"}',
    );
    final editing = _gateway('{}').rebuild((b) => b..label = 'Edited');
    final result = editingReducer(editing, loaded)!;

    expect(result.config, '{"apiKey":"a"}');
    expect(result.label, 'Edited');
    expect(result.isChanged, isFalse);

    // Another gateway, or a config which is already there
    final other = _gateway('{}', id: 'gw2');
    expect(editingReducer(other, loaded), other);
    final typed = _gateway('{"apiKey":"typed"}');
    expect(editingReducer(typed, loaded), typed);
  });
}
