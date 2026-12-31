import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_redux/flutter_redux.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:redux/redux.dart';

import 'package:invoiceninja_flutter/constants.dart';
import 'package:invoiceninja_flutter/data/models/company_gateway_model.dart';
import 'package:invoiceninja_flutter/data/models/group_model.dart';
import 'package:invoiceninja_flutter/data/models/models.dart';
import 'package:invoiceninja_flutter/data/models/serializers.dart';
import 'package:invoiceninja_flutter/main_app.dart';
import 'package:invoiceninja_flutter/redux/app/app_reducer.dart';
import 'package:invoiceninja_flutter/redux/app/app_state.dart';
import 'package:invoiceninja_flutter/redux/company_gateway/company_gateway_actions.dart';
import 'package:invoiceninja_flutter/redux/settings/settings_actions.dart';
import 'package:invoiceninja_flutter/redux/ui/pref_state.dart';
import 'package:invoiceninja_flutter/ui/company_gateway/edit/company_gateway_edit_vm.dart';
import 'package:invoiceninja_flutter/ui/settings/email_settings_vm.dart';
import 'package:invoiceninja_flutter/utils/localization.dart';

const _mask = '**********';
const _headers = {
  'x-app-version': '5.99.0',
  'x-minimum-client-version': '5.0.0',
  'content-type': 'application/json',
};

http.Response _answer(int status, Object body) =>
    http.Response(json.encode(body), status, headers: _headers);

final _refused = _answer(412, {'message': 'Invalid Password'});

Store<AppState> _store({
  required CompanyEntity company,
  GatewayEntity? gateway,
}) {
  final state =
      AppState(
        prefState: PrefState(),
        reportErrors: false,
        isWhiteLabeled: false,
        url: 'https://example.com/api/v1',
      ).rebuild(
        (b) => b
          ..userCompanyStates[0] = b.userCompanyStates[0].rebuild(
            (b) => b
              ..userCompany.company.replace(company)
              ..userCompany.isAdmin = true
              ..userCompany.isOwner = true
              ..userCompany.account.plan = kPlanPro
              ..userCompany.user.hasPassword = true,
          ),
      );

  return Store<AppState>(
    appReducer,
    initialState: gateway == null
        ? state
        : state.rebuild((b) => b..staticState.gatewayMap[gateway.id] = gateway),
  );
}

Future<void> _pump(WidgetTester tester, Store<AppState> store, Widget screen) =>
    tester.pumpWidget(
      StoreProvider<AppState>(
        store: store,
        child: MaterialApp(
          navigatorKey: navigatorKey,
          supportedLocales: const [Locale('en')],
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: screen,
        ),
      ),
    );

Future<void> _enterPassword(WidgetTester tester) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    ),
    'pw',
  );
  await tester.tap(find.text('SUBMIT'));
  await tester.pumpAndSettle();
}

String _password(http.BaseRequest request) =>
    utf8.decode(base64.decode(request.headers['X-API-PASSWORD-BASE64'] ?? ''));

void main() {
  void useDesktop(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('gateway credentials', () {
    final gateway = GatewayEntity().rebuild(
      (b) => b
        ..id = kGatewayStripe
        ..name = 'Stripe'
        ..fields = '{"apiKey":""}',
    );
    final saved = CompanyGatewayEntity(id: 'gw1').rebuild(
      (b) => b
        ..gatewayId = kGatewayStripe
        ..label = 'Stripe'
        ..config = '{}',
    );

    http.Response config(String config) => _answer(200, {
      'data': serializers.serializeWith(
        CompanyGatewayEntity.serializer,
        saved.rebuild((b) => b..config = config),
      ),
    });

    Future<Store<AppState>> open(WidgetTester tester) async {
      useDesktop(tester);
      final store = _store(
        company: CompanyEntity().rebuild((b) => b..id = 'c1'),
        gateway: gateway,
      );
      store.dispatch(EditCompanyGateway(companyGateway: saved));
      await _pump(tester, store, const CompanyGatewayEditScreen());
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('open by themselves when no password is needed', (
      tester,
    ) async {
      await http.runWithClient(() async {
        final store = await open(tester);

        expect(find.widgetWithText(TextFormField, 'key_1'), findsOneWidget);
        expect(find.text('SHOW'), findsNothing);
        expect(store.state.companyGatewayUIState.editing!.isChanged, isFalse);
        // Only the form has it
        expect(store.state.companyGatewayState.map, isEmpty);
      }, () => MockClient((_) async => config('{"apiKey":"key_1"}')));
    });

    testWidgets('ask for the password only once Show is pressed', (
      tester,
    ) async {
      await http.runWithClient(
        () async {
          final store = await open(tester);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.widgetWithText(TextFormField, 'key_1'), findsNothing);

          await tester.tap(find.text('SHOW'));
          await tester.pumpAndSettle();
          await _enterPassword(tester);

          expect(find.widgetWithText(TextFormField, 'key_1'), findsOneWidget);
          expect(store.state.companyGatewayUIState.editing!.isChanged, isFalse);
        },
        () => MockClient(
          (request) async => _password(request) == 'pw'
              ? config('{"apiKey":"key_1"}')
              : _refused,
        ),
      );
    });

    testWidgets('are a blank form when there really are none', (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        expect(
          find.byKey(const ValueKey<String?>('Secret Key')),
          findsOneWidget,
        );
        expect(find.text('SHOW'), findsNothing);
      }, () => MockClient((_) async => config('{}')));
    });
  });

  group('email settings', () {
    final company = CompanyEntity().rebuild(
      (b) => b
        ..id = 'c1'
        ..settings.emailSendingMethod =
            SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK
        ..settings.postmarkSecret = _mask
        ..settings.enableMilitaryTime = false,
    );
    final field = find.byKey(const ValueKey<String?>('API Token'));
    final eye = find.descendant(
      of: field,
      matching: find.byIcon(Icons.visibility),
    );
    String text(WidgetTester tester) =>
        tester.widget<TextFormField>(field).controller!.text;

    Future<Store<AppState>> open(
      WidgetTester tester, {
      GroupEntity? group,
    }) async {
      useDesktop(tester);
      final store = _store(company: company);
      store.dispatch(
        ViewSettings(
          company: company,
          group: group,
          section: kSettingsEmailSettings,
        ),
      );
      await _pump(tester, store, const EmailSettingsScreen());
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('typing takes the place of the mask', (tester) async {
      final store = await open(tester);
      await tester.enterText(field, '${_mask}a');
      await tester.pumpAndSettle();

      expect(text(tester), 'a');
      expect(store.state.uiState.settingsUIState.settings.postmarkSecret, 'a');
    });

    testWidgets('the eye shows the real value, and nothing is changed', (
      tester,
    ) async {
      final urls = <String>[];
      await http.runWithClient(
        () async {
          final store = await open(tester);
          await tester.tap(eye);
          await tester.pumpAndSettle();
          await _enterPassword(tester);

          expect(text(tester), 'real');
          final settings = store.state.uiState.settingsUIState;
          expect(settings.isChanged, isFalse);
          expect(settings.settings.postmarkSecret, _mask);
          expect(urls.last, contains('/companies/c1/reveal_settings'));

          await tester.tap(
            find.descendant(
              of: field,
              matching: find.byIcon(Icons.visibility_off),
            ),
          );
          await tester.pumpAndSettle();
          expect(text(tester), _mask);
          expect(store.state.uiState.settingsUIState.isChanged, isFalse);
        },
        () => MockClient((request) async {
          urls.add('${request.url}');
          return _password(request) == 'pw'
              ? _answer(200, {
                  'data': {
                    'settings': {'postmark_secret': 'real'},
                  },
                })
              : _refused;
        }),
      );
    });

    testWidgets('a server without the route loses the eye', (tester) async {
      await http.runWithClient(() async {
        await open(tester);
        await tester.tap(eye);
        await tester.pumpAndSettle();

        expect(find.textContaining('404'), findsOneWidget);
        expect(eye, findsNothing);
        expect(text(tester), _mask);
      }, () => MockClient((_) async => _answer(404, {'message': 'Missing'})));
    });

    testWidgets('the SMTP login has no eye: the server never sends it', (
      tester,
    ) async {
      useDesktop(tester);
      final smtp = company.rebuild(
        (b) => b
          ..smtpUsername = '********'
          ..smtpPassword = '********'
          ..settings.emailSendingMethod =
              SettingsEntity.EMAIL_SENDING_METHOD_SMTP,
      );
      final store = _store(company: smtp);
      store.dispatch(
        ViewSettings(company: smtp, section: kSettingsEmailSettings),
      );
      await _pump(tester, store, const EmailSettingsScreen());
      await tester.pumpAndSettle();

      final password = find.byKey(const ValueKey<String?>('Password'));
      await tester.ensureVisible(password);
      expect(find.byIcon(Icons.visibility), findsNothing);
      expect(
        tester
            .widget<EditableText>(
              find.descendant(
                of: password,
                matching: find.byType(EditableText),
              ),
            )
            .obscureText,
        isTrue,
      );
      await tester.enterText(password, 'hunter2hunter2');
      expect(
        store.state.uiState.settingsUIState.company.smtpPassword,
        'hunter2hunter2',
      );
    });

    testWidgets('a group starts empty, with no eye', (tester) async {
      await open(
        tester,
        group: GroupEntity(
          id: 'g1',
        ).rebuild((b) => b..settings.replace(company.settings)),
      );
      expect(field, findsOneWidget);
      expect(text(tester), '');
      expect(eye, findsNothing);
    });
  });
}
