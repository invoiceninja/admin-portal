// Flutter imports:
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Package imports:
import 'package:flutter_redux/flutter_redux.dart';
import 'package:invoiceninja_flutter/data/web_client.dart';
import 'package:invoiceninja_flutter/redux/app/app_actions.dart';
import 'package:invoiceninja_flutter/utils/dialogs.dart';
import 'package:invoiceninja_flutter/utils/formatting.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

// Project imports:
import 'package:invoiceninja_flutter/constants.dart';
import 'package:invoiceninja_flutter/data/models/models.dart';
import 'package:invoiceninja_flutter/redux/app/app_state.dart';
import 'package:invoiceninja_flutter/redux/auth/auth_actions.dart';
import 'package:invoiceninja_flutter/redux/settings/settings_actions.dart';
import 'package:invoiceninja_flutter/redux/user/user_selectors.dart';
import 'package:invoiceninja_flutter/ui/app/edit_scaffold.dart';
import 'package:invoiceninja_flutter/ui/app/form_card.dart';
import 'package:invoiceninja_flutter/ui/app/forms/app_dropdown_button.dart';
import 'package:invoiceninja_flutter/ui/app/forms/app_form.dart';
import 'package:invoiceninja_flutter/ui/app/forms/bool_dropdown_button.dart';
import 'package:invoiceninja_flutter/ui/app/forms/decorated_form_field.dart';
import 'package:invoiceninja_flutter/ui/app/forms/dynamic_selector.dart';
import 'package:invoiceninja_flutter/ui/settings/email_settings_vm.dart';
import 'package:invoiceninja_flutter/utils/localization.dart';
import 'package:invoiceninja_flutter/utils/masked_value.dart';
import 'package:invoiceninja_flutter/utils/platforms.dart';

class EmailSettings extends StatefulWidget {
  const EmailSettings({Key? key, required this.viewModel}) : super(key: key);

  final EmailSettingsVM viewModel;

  @override
  _EmailSettingsState createState() => _EmailSettingsState();
}

class _EmailSettingsState extends State<EmailSettings> {
  static final GlobalKey<FormState> _formKey = GlobalKey<FormState>(
    debugLabel: '_emailSettings',
  );

  FocusScopeNode? _focusNode;

  final _fromNameController = TextEditingController();
  final _replyToEmailController = TextEditingController();
  final _replyToNameController = TextEditingController();
  final _bccEmailController = TextEditingController();
  final _emailStyleCustomController = TextEditingController();
  final _emailSignatureController = TextEditingController();
  final _postmarkSecretController = TextEditingController();
  final _brevoSecretController = TextEditingController();
  final _mailgunSecretController = TextEditingController();
  final _mailgunDomainController = TextEditingController();
  final _customSendingEmailController = TextEditingController();
  final _smtpHostController = TextEditingController();
  final _smtpPortController = TextEditingController();
  final _smtpUsernameController = TextEditingController();
  final _smtpPasswordController = TextEditingController();
  final _smtpLocalDomainController = TextEditingController();
  final _sesSecretKeyController = TextEditingController();
  final _sesAccessKeyController = TextEditingController();
  final _sesRegionController = TextEditingController();
  final _sesTopicArnController = TextEditingController();
  final _sesFromAddressController = TextEditingController();

  List<TextEditingController> _controllers = [];

  final _revealed = RevealedValues<TextEditingController>();
  Map<String, dynamic>? _revealedCompany;
  bool _canReveal = true;
  bool _isRevealing = false;

  @override
  void initState() {
    super.initState();

    _focusNode = FocusScopeNode();
  }

  @override
  void dispose() {
    _focusNode!.dispose();
    _controllers.forEach((dynamic controller) {
      controller.removeListener(_onChanged);
      controller.dispose();
    });
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    _controllers = [
      _fromNameController,
      _replyToEmailController,
      _replyToNameController,
      _bccEmailController,
      _emailStyleCustomController,
      _emailSignatureController,
      _postmarkSecretController,
      _brevoSecretController,
      _mailgunSecretController,
      _mailgunDomainController,
      _customSendingEmailController,
      _smtpHostController,
      _smtpPortController,
      _smtpUsernameController,
      _smtpPasswordController,
      _smtpLocalDomainController,
      _sesAccessKeyController,
      _sesSecretKeyController,
      _sesRegionController,
      _sesTopicArnController,
      _sesFromAddressController,
    ];

    _controllers.forEach(
      (dynamic controller) => controller.removeListener(_onChanged),
    );

    final viewModel = widget.viewModel;
    final company = viewModel.company;
    final settings = viewModel.settings;

    _fromNameController.text = settings.emailFromName ?? '';
    _replyToEmailController.text = settings.replyToEmail ?? '';
    _replyToNameController.text = settings.replyToName ?? '';
    _bccEmailController.text = settings.bccEmail ?? '';
    _emailStyleCustomController.text = settings.emailStyleCustom ?? '';
    _emailSignatureController.text = settings.emailSignature ?? '';
    _postmarkSecretController.text = _shownValue(
      _postmarkSecretController,
      settings.postmarkSecret ?? '',
    );
    _customSendingEmailController.text = settings.customSendingEmail ?? '';
    _brevoSecretController.text = _shownValue(
      _brevoSecretController,
      settings.brevoSecret ?? '',
    );
    _mailgunSecretController.text = _shownValue(
      _mailgunSecretController,
      settings.mailgunSecret ?? '',
    );
    _mailgunDomainController.text = settings.mailgunDomain ?? '';
    _smtpHostController.text = company.smtpHost;
    _smtpPortController.text = company.smtpPort.toString();
    _smtpUsernameController.text = _shownValue(
      _smtpUsernameController,
      company.smtpUsername,
    );
    _smtpPasswordController.text = _shownValue(
      _smtpPasswordController,
      company.smtpPassword,
    );
    _smtpLocalDomainController.text = company.smtpLocalDomain;
    _sesSecretKeyController.text = _shownValue(
      _sesSecretKeyController,
      settings.sesSecretKey ?? '',
    );
    _sesAccessKeyController.text = _shownValue(
      _sesAccessKeyController,
      settings.sesAccessKey ?? '',
    );
    _sesRegionController.text = settings.sesRegion ?? '';
    _sesTopicArnController.text = settings.sesTopicArn ?? '';
    _sesFromAddressController.text = settings.sesFromAddress ?? '';

    _controllers.forEach(
      (dynamic controller) => controller.addListener(_onChanged),
    );

    super.didChangeDependencies();
  }

  void _onChanged() {
    final emailFromName = _fromNameController.text.trim();
    final replyToEmail = _replyToEmailController.text.trim();
    final replyToName = _replyToNameController.text.trim();
    final bccEmail = _bccEmailController.text.trim();
    final emailStyleCustom = _emailStyleCustomController.text.trim();
    final emailSignature = _emailSignatureController.text.trim();
    final postmarkSecret = _storedValue(_postmarkSecretController);
    final brevoSecret = _storedValue(_brevoSecretController);
    final mailgunSecret = _storedValue(_mailgunSecretController);
    final mailgunDomain = _mailgunDomainController.text.trim();
    final customSendingEmail = _customSendingEmailController.text.trim();
    final sesSecretKey = _storedValue(_sesSecretKeyController);
    final sesAccessKey = _storedValue(_sesAccessKeyController);
    final sesRegion = _sesRegionController.text.trim();
    final sesTopicArn = _sesTopicArnController.text.trim();
    final sesFromAddress = _sesFromAddressController.text.trim();

    final viewModel = widget.viewModel;
    final isFiltered = viewModel.state.settingsUIState.isFiltered;
    final settings = viewModel.settings.rebuild(
      (b) => b
        ..emailFromName = isFiltered && emailFromName.isEmpty
            ? null
            : emailFromName
        ..replyToEmail = isFiltered && replyToEmail.isEmpty
            ? null
            : replyToEmail
        ..replyToName = isFiltered && replyToName.isEmpty ? null : replyToName
        ..bccEmail = isFiltered && bccEmail.isEmpty ? null : bccEmail
        ..emailStyleCustom = isFiltered && emailStyleCustom.isEmpty
            ? null
            : emailStyleCustom
        ..emailSignature = isFiltered && emailSignature.isEmpty
            ? null
            : emailSignature
        ..postmarkSecret = isFiltered && postmarkSecret.isEmpty
            ? null
            : postmarkSecret
        ..brevoSecret = isFiltered && brevoSecret.isEmpty ? null : brevoSecret
        ..mailgunSecret = isFiltered && mailgunSecret.isEmpty
            ? null
            : mailgunSecret
        ..mailgunDomain = isFiltered && mailgunDomain.isEmpty
            ? null
            : mailgunDomain
        ..customSendingEmail = isFiltered && customSendingEmail.isEmpty
            ? null
            : customSendingEmail
        ..sesAccessKey = isFiltered && sesAccessKey.isEmpty
            ? null
            : sesAccessKey
        ..sesSecretKey = isFiltered && sesSecretKey.isEmpty
            ? null
            : sesSecretKey
        ..sesRegion = isFiltered && sesRegion.isEmpty ? null : sesRegion
        ..sesTopicArn = isFiltered && sesTopicArn.isEmpty ? null : sesTopicArn
        ..sesFromAddress = isFiltered && sesFromAddress.isEmpty
            ? null
            : sesFromAddress,
    );
    if (settings != viewModel.settings) {
      viewModel.onSettingsChanged(settings);
    }

    final company = viewModel.company.rebuild(
      (b) => b
        ..smtpHost = _smtpHostController.text.trim()
        ..smtpPort = parseInt(_smtpPortController.text.trim())
        ..smtpUsername = _storedValue(_smtpUsernameController)
        ..smtpPassword = _storedValue(_smtpPasswordController)
        ..smtpLocalDomain = _smtpLocalDomainController.text.trim(),
    );
    if (company != viewModel.company) {
      viewModel.onCompanyChanged(company);
    }
  }

  /// A group or a client can't have a masked value, it starts empty
  String _shownValue(TextEditingController controller, String stored) =>
      widget.viewModel.state.settingsUIState.isFiltered && isMaskedValue(stored)
      ? ''
      : _revealed.toText(controller, stored);

  String _storedValue(TextEditingController controller) =>
      _revealed.toStored(controller, controller.text.trim());

  /// The eye on a field the server sent a masked value for. Only the company's
  /// own values can be loaded, not those of a group or a client.
  IconButton? _revealButton(
    TextEditingController controller,
    List<String> path,
  ) {
    final isRevealed = _revealed.isRevealed(controller, controller.text);

    if (widget.viewModel.state.settingsUIState.isFiltered ||
        (!isRevealed && !(_canReveal && isMaskedValue(controller.text)))) {
      return null;
    }

    final localization = AppLocalization.of(context)!;

    return IconButton(
      tooltip: isRevealed ? localization.hide : localization.show,
      icon: Icon(isRevealed ? Icons.visibility_off : Icons.visibility),
      onPressed: _isRevealing
          ? null
          : () {
              if (isRevealed) {
                final mask = _revealed.maskOf(controller)!;
                _revealed.hide(controller);
                _showText(controller, mask);
              } else if (_revealedCompany != null) {
                _reveal(controller, path);
              } else {
                _loadRevealedCompany(controller, path);
              }
            },
    );
  }

  void _reveal(TextEditingController controller, List<String> path) {
    dynamic value = _revealedCompany;
    for (final key in path) {
      value = value is Map ? value[key] : null;
    }

    final mask = controller.text;
    final text = '${value ?? ''}'.trim();

    if (text.isEmpty || isMaskedValue(text) || !isMaskedValue(mask)) {
      return;
    }

    _revealed.reveal(controller, mask: mask, value: text);
    _showText(controller, text);
  }

  /// Changes what a field shows, without it counting as an edit
  void _showText(TextEditingController controller, String text) {
    controller.removeListener(_onChanged);
    setState(() => controller.text = text);
    controller.addListener(_onChanged);
  }

  Future<void> _loadRevealedCompany(
    TextEditingController controller,
    List<String> path, {
    String? password,
    String? idToken,
  }) async {
    final store = StoreProvider.of<AppState>(context);
    final state = widget.viewModel.state;
    final credentials = state.credentials;
    final hasPassword =
        (password ?? '').isNotEmpty || (idToken ?? '').isNotEmpty;

    setState(() => _isRevealing = true);

    try {
      final dynamic response = await WebClient().post(
        '${credentials.url}/companies/${state.company.id}/reveal_settings',
        credentials.token,
        password: password,
        idToken: idToken,
      );

      if (hasPassword) {
        store.dispatch(UserVerifiedPassword());
      }

      if (!mounted) {
        return;
      }

      setState(() => _isRevealing = false);
      _revealedCompany = response['data'];
      _reveal(controller, path);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isRevealing = false;
        // A server without the route
        _canReveal = !'$error'.startsWith('404');
      });

      if ('$error'.startsWith('412')) {
        store.dispatch(UserUnverifiedPassword());

        if (!hasPassword) {
          passwordCallback(
            context: context,
            callback: (password, idToken) {
              if (mounted) {
                _loadRevealedCompany(
                  controller,
                  path,
                  password: password,
                  idToken: idToken,
                );
              }
            },
          );
          return;
        }
      }

      showErrorDialog(message: '$error');
    }
  }

  void _onSavePressed(BuildContext context) {
    final bool isValid = _formKey.currentState!.validate();

    if (!isValid) {
      return;
    }

    widget.viewModel.onSavePressed(context);
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalization.of(context)!;
    final viewModel = widget.viewModel;
    final state = viewModel.state;
    final settings = viewModel.settings;
    final settingsUIState = state.settingsUIState;
    final gmailUserIds = memoizedGmailUserList(viewModel.state.userState.map);
    final microsoftUserIds = memoizedMicrosoftUserList(
      viewModel.state.userState.map,
    );

    final gmailSendingUserId = settings.gmailSendingUserId ?? '';
    final disableSave =
        [
          SettingsEntity.EMAIL_SENDING_METHOD_GMAIL,
          SettingsEntity.EMAIL_SENDING_METHOD_MICROSOFT,
        ].contains(settings.emailSendingMethod) &&
        (gmailSendingUserId.isEmpty || gmailSendingUserId == '0');

    return EditScaffold(
      title: localization.emailSettings,
      onSavePressed: disableSave ? null : _onSavePressed,
      body: AppForm(
        formKey: _formKey,
        focusNode: _focusNode,
        children: <Widget>[
          FormCard(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppDropdownButton<String>(
                showBlank: settingsUIState.isFiltered,
                labelText: localization.emailProvider,
                value: settings.emailSendingMethod,
                onChanged: (dynamic value) {
                  viewModel.onSettingsChanged(
                    settings.rebuild((b) => b..emailSendingMethod = value),
                  );
                },
                items: [
                  if (state.isHosted) ...[
                    DropdownMenuItem(
                      child: Text('Postmark (invoicing.co)'),
                      value:
                          SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK_HOSTED,
                    ),
                    DropdownMenuItem(
                      child: Text('Mailgun (invoicing.co)'),
                      value: SettingsEntity.EMAIL_SENDING_METHOD_MAILGUN_HOSTED,
                    ),
                    DropdownMenuItem(
                      child: Text('Amazon SES (invoicing.co)'),
                      value: SettingsEntity.EMAIL_SENDING_METHOD_SES_HOSTED,
                    ),
                  ] else
                    DropdownMenuItem(
                      child: Text(''),
                      value:
                          SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK_HOSTED,
                    ),
                  if (state.isProPlan)
                    DropdownMenuItem(
                      child: Text('SMTP'),
                      value: SettingsEntity.EMAIL_SENDING_METHOD_SMTP,
                    ),
                  if (viewModel.state.isHosted) ...[
                    DropdownMenuItem(
                      child: Text('Gmail'),
                      value: SettingsEntity.EMAIL_SENDING_METHOD_GMAIL,
                    ),
                  ],
                  DropdownMenuItem(
                    child: Text('Microsoft'),
                    value: SettingsEntity.EMAIL_SENDING_METHOD_MICROSOFT,
                  ),
                  DropdownMenuItem(
                    child: Text('Postmark'),
                    value: SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK,
                  ),
                  DropdownMenuItem(
                    child: Text('Mailgun'),
                    value: SettingsEntity.EMAIL_SENDING_METHOD_MAILGUN,
                  ),
                  DropdownMenuItem(
                    child: Text('Amazon SES'),
                    value: SettingsEntity.EMAIL_SENDING_METHOD_SES,
                  ),
                  DropdownMenuItem(
                    child: Text('Brevo'),
                    value: SettingsEntity.EMAIL_SENDING_METHOD_BREVO,
                  ),
                ],
              ),
              if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_GMAIL)
                if (gmailUserIds.isEmpty) ...[
                  SizedBox(height: 20),
                  if (isApple() || isDesktopOS())
                    Text(
                      localization.useWebAppToConnectGmail,
                      textAlign: TextAlign.center,
                    )
                  else
                    OutlinedButton(
                      child: Text(localization.connectGmail.toUpperCase()),
                      onPressed: () {
                        final store = StoreProvider.of<AppState>(context);
                        store.dispatch(
                          ViewSettings(
                            section: kSettingsUserDetails,
                            force: true,
                          ),
                        );
                      },
                    ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: DynamicSelector(
                      onChanged: (userId) => viewModel.onSettingsChanged(
                        settings.rebuild((b) => b..gmailSendingUserId = userId),
                      ),
                      entityType: EntityType.user,
                      entityId: settings.gmailSendingUserId,
                      entityIds: gmailUserIds,
                      overrideSuggestedLabel: (entity) {
                        final user = entity as UserEntity;
                        return '${user.fullName} • ${user.email}';
                      },
                    ),
                  )
              else if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_MICROSOFT)
                if (microsoftUserIds.isEmpty) ...[
                  SizedBox(height: 20),
                  if (isApple() || !kIsWeb)
                    Text(
                      localization.useWebAppToConnectMicrosoft,
                      textAlign: TextAlign.center,
                    )
                  else
                    OutlinedButton(
                      child: Text(localization.connectMicrosoft.toUpperCase()),
                      onPressed: () {
                        final store = StoreProvider.of<AppState>(context);
                        store.dispatch(
                          ViewSettings(
                            section: kSettingsUserDetails,
                            force: true,
                          ),
                        );
                      },
                    ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: DynamicSelector(
                      onChanged: (userId) => viewModel.onSettingsChanged(
                        settings.rebuild((b) => b..gmailSendingUserId = userId),
                      ),
                      entityType: EntityType.user,
                      entityId: settings.gmailSendingUserId,
                      entityIds: microsoftUserIds,
                      overrideSuggestedLabel: (entity) {
                        final user = entity as UserEntity;
                        return '${user.fullName} • ${user.email}';
                      },
                    ),
                  )
              else if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK) ...[
                DecoratedFormField(
                  label: localization.apiToken,
                  controller: _postmarkSecretController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_postmarkSecretController, [
                    'settings',
                    'postmark_secret',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
              ] else if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_MAILGUN) ...[
                DecoratedFormField(
                  label: localization.apiKey,
                  controller: _mailgunSecretController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_mailgunSecretController, [
                    'settings',
                    'mailgun_secret',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.domain,
                  controller: _mailgunDomainController,
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                AppDropdownButton<String>(
                  labelText: localization.endpoint,
                  value: settings.mailgunEndpoint,
                  onChanged: (dynamic value) {
                    viewModel.onSettingsChanged(
                      settings.rebuild((b) => b..mailgunEndpoint = value),
                    );
                  },
                  items:
                      [
                            SettingsEntity.MAILGUN_ENDPOINT_US,
                            SettingsEntity.MAILGUN_ENDPOINT_EU,
                          ]
                          .map(
                            (endpoint) => DropdownMenuItem<String>(
                              child: Text(endpoint),
                              value: endpoint,
                            ),
                          )
                          .toList(),
                ),
              ] else if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_BREVO) ...[
                DecoratedFormField(
                  label: localization.secret,
                  controller: _brevoSecretController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_brevoSecretController, [
                    'settings',
                    'brevo_secret',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
              ] else if (settings.emailSendingMethod ==
                  SettingsEntity.EMAIL_SENDING_METHOD_SES) ...[
                DecoratedFormField(
                  label: localization.secretKey,
                  controller: _sesSecretKeyController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_sesSecretKeyController, [
                    'settings',
                    'ses_secret_key',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.accessKey,
                  controller: _sesAccessKeyController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_sesAccessKeyController, [
                    'settings',
                    'ses_access_key',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.region,
                  controller: _sesRegionController,
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.fromAddress,
                  controller: _sesFromAddressController,
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                ),
                DecoratedFormField(
                  label: localization.topicArn,
                  controller: _sesTopicArnController,
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                ),
              ] else if (settings.emailSendingMethod ==
                      SettingsEntity.EMAIL_SENDING_METHOD_SMTP &&
                  !settingsUIState.isFiltered) ...[
                DecoratedFormField(
                  label: localization.host,
                  controller: _smtpHostController,
                  keyboardType: TextInputType.url,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.port,
                  controller: _smtpPortController,
                  keyboardType: TextInputType.number,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                AppDropdownButton<String>(
                  labelText: localization.encryption,
                  value: viewModel.company.smtpEncryption,
                  onChanged: (value) {
                    viewModel.onCompanyChanged(
                      viewModel.company.rebuild(
                        (b) => b..smtpEncryption = value,
                      ),
                    );
                  },
                  items: [
                    DropdownMenuItem(
                      child: Text(CompanyEntity.SMTP_ENCRYPTION_TLS),
                      value: CompanyEntity.SMTP_ENCRYPTION_TLS,
                    ),
                    DropdownMenuItem(
                      child: Text(CompanyEntity.SMTP_ENCRYPTION_STARTTLS),
                      value: CompanyEntity.SMTP_ENCRYPTION_STARTTLS,
                    ),
                  ],
                ),
                DecoratedFormField(
                  label: localization.username,
                  controller: _smtpUsernameController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_smtpUsernameController, [
                    'smtp_username',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.password,
                  obscureText: !_revealed.isRevealed(
                    _smtpPasswordController,
                    _smtpPasswordController.text,
                  ),
                  controller: _smtpPasswordController,
                  inputFormatters: const [MaskedValueFormatter()],
                  suffixIconButton: _revealButton(_smtpPasswordController, [
                    'smtp_password',
                  ]),
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                  validator: (value) => value.trim().isEmpty
                      ? localization.pleaseEnterAValue
                      : null,
                ),
                DecoratedFormField(
                  label: localization.localDomain,
                  controller: _smtpLocalDomainController,
                  keyboardType: TextInputType.url,
                  onSavePressed: _onSavePressed,
                ),
                SizedBox(height: 10),
                BoolDropdownButton(
                  label: localization.verifyPeer,
                  value: viewModel.company.smtpVerifyPeer,
                  onChanged: (value) {
                    viewModel.onCompanyChanged(
                      viewModel.company.rebuild(
                        (b) => b..smtpVerifyPeer = value,
                      ),
                    );
                  },
                ),
                SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () async {
                    final credentials = state.credentials;
                    final url = '${credentials.url}/smtp/check';
                    final company = viewModel.company;

                    final data = {
                      'smtp_host': company.smtpHost,
                      'smtp_port': company.smtpPort,
                      'smtp_encryption': company.smtpEncryption,
                      'smtp_username': company.smtpUsername,
                      'smtp_password': company.smtpPassword,
                      'smtp_local_domain': company.smtpLocalDomain,
                      'smtp_verify_peer': company.smtpVerifyPeer,
                    };

                    final store = StoreProvider.of<AppState>(context);
                    store.dispatch(StartSaving());

                    try {
                      await WebClient().post(
                        url,
                        credentials.token,
                        data: json.encode(data),
                      );
                      store.dispatch(StopSaving());
                      showMessageDialog(message: localization.testEmailSent);
                    } catch (error) {
                      store.dispatch(StopSaving());
                      showErrorDialog(message: '$error');
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(localization.sendTestEmail.toUpperCase()),
                  ),
                ),
              ],
            ],
          ),
          FormCard(
            children: <Widget>[
              if ([
                SettingsEntity.EMAIL_SENDING_METHOD_MAILGUN,
                SettingsEntity.EMAIL_SENDING_METHOD_POSTMARK,
                SettingsEntity.EMAIL_SENDING_METHOD_SMTP,
              ].contains(settings.emailSendingMethod))
                DecoratedFormField(
                  label: localization.fromEmail,
                  controller: _customSendingEmailController,
                  keyboardType: TextInputType.text,
                  onSavePressed: _onSavePressed,
                ),
              DecoratedFormField(
                label: localization.fromName,
                controller: _fromNameController,
                onSavePressed: _onSavePressed,
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.words,
              ),
              DecoratedFormField(
                label: localization.replyToEmail,
                controller: _replyToEmailController,
                keyboardType: TextInputType.emailAddress,
                onSavePressed: _onSavePressed,
              ),
              DecoratedFormField(
                label: localization.replyToName,
                controller: _replyToNameController,
                onSavePressed: _onSavePressed,
                keyboardType: TextInputType.text,
                textCapitalization: TextCapitalization.words,
              ),
              DecoratedFormField(
                label: localization.bccEmail,
                controller: _bccEmailController,
                keyboardType: TextInputType.emailAddress,
                hint: localization.commaSeparatedList,
                onSavePressed: _onSavePressed,
              ),
              AppDropdownButton<int>(
                showBlank: true,
                labelText: localization.sendTime,
                value: settings.entitySendTime,
                blankValue: null,
                onChanged: (dynamic value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..entitySendTime = value),
                ),
                items: List<int>.generate(24, (i) => i).map((value) {
                  final hour = value + 1;
                  String timeLabel;
                  if (viewModel.state.company.settings.enableMilitaryTime!) {
                    timeLabel = '$hour:00';
                  } else {
                    if (hour > 12) {
                      timeLabel = '${hour - 12}:00 ';
                    } else {
                      timeLabel = '$hour:00 ';
                    }

                    if (hour < 12 || hour == 24) {
                      timeLabel += 'AM';
                    } else {
                      timeLabel += 'PM';
                    }
                  }
                  return DropdownMenuItem(child: Text(timeLabel), value: hour);
                }).toList(),
              ),
              /*
              SizedBox(height: 10),
              BoolDropdownButton(
                label: localization.enableMarkup,
                helpLabel: localization.enableMarkupHelp,
                value: settings.enableEmailMarkup,
                iconData: kIsWeb ? Icons.email : MdiIcons.solidEnvelope,
                onChanged: (value) => viewModel.onSettingsChanged(
                    settings.rebuild((b) => b..enableEmailMarkup = value)),
              ),
               */
            ],
          ),
          FormCard(
            children: <Widget>[
              AppDropdownButton<String>(
                labelText: localization.emailDesign,
                value: viewModel.settings.emailStyle,
                onChanged: (dynamic value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..emailStyle = value),
                ),
                items: [
                  DropdownMenuItem(
                    child: Text(localization.plain),
                    value: kEmailDesignPlain,
                  ),
                  DropdownMenuItem(
                    child: Text(localization.light),
                    value: kEmailDesignLight,
                  ),
                  DropdownMenuItem(
                    child: Text(localization.dark),
                    value: kEmailDesignDark,
                  ),
                  DropdownMenuItem(
                    child: Text(localization.custom),
                    value: kEmailDesignCustom,
                  ),
                ],
              ),
              AppDropdownButton<String>(
                showBlank: true,
                labelText: localization.emailAlignment,
                value: viewModel.settings.emailAlignment,
                onChanged: (dynamic value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..emailAlignment = value),
                ),
                items: [
                  DropdownMenuItem(
                    child: Text(localization.left),
                    value: SettingsEntity.EMAIL_ALIGNMENT_LEFT,
                  ),
                  DropdownMenuItem(
                    child: Text(localization.center),
                    value: SettingsEntity.EMAIL_ALIGNMENT_CENTER,
                  ),
                  DropdownMenuItem(
                    child: Text(localization.right),
                    value: SettingsEntity.EMAIL_ALIGNMENT_RIGHT,
                  ),
                ],
              ),
              if (settings.emailStyle == kEmailDesignCustom) ...[
                SizedBox(height: 10),
                DecoratedFormField(
                  label: localization.custom,
                  controller: _emailStyleCustomController,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  hint: localization.addBodyVariableMessage.replaceFirst(
                    ':body',
                    '\$body',
                  ),
                ),
              ],
              DecoratedFormField(
                label: localization.emailSignature,
                controller: _emailSignatureController,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
              ),
              if (!settingsUIState.isFiltered) SizedBox(height: 16),
              BoolDropdownButton(
                label: localization.showEmailFooter,
                value: settingsUIState.isFiltered
                    ? settings.showEmailFooter
                    : (settings.showEmailFooter ?? true),
                iconData: MdiIcons.textBox,
                onChanged: (value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..showEmailFooter = value),
                ),
              ),
            ],
          ),
          FormCard(
            isLast: true,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              BoolDropdownButton(
                label: localization.attachPdf,
                value: settings.pdfEmailAttachment,
                iconData: MdiIcons.filePdfBox,
                onChanged: (value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..pdfEmailAttachment = value),
                ),
              ),
              BoolDropdownButton(
                label: localization.attachDocuments,
                value: settings.documentEmailAttachment,
                iconData: MdiIcons.fileImage,
                onChanged: (value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..documentEmailAttachment = value),
                ),
              ),
              BoolDropdownButton(
                label: localization.attachUbl,
                value: settings.ublEmailAttachment,
                iconData: MdiIcons.xml,
                onChanged: (value) => viewModel.onSettingsChanged(
                  settings.rebuild((b) => b..ublEmailAttachment = value),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
