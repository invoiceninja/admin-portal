import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_styled_toast/flutter_styled_toast.dart';
import 'package:invoiceninja_flutter/data/models/client_model.dart';
import 'package:invoiceninja_flutter/ui/app/icon_text.dart';
import 'package:invoiceninja_flutter/utils/localization.dart';
import 'package:invoiceninja_flutter/utils/portal.dart';

enum PortalLinkStyle { buttons, dropdown }

class PortalLinks extends StatelessWidget {
  const PortalLinks({
    Key? key,
    required this.viewLink,
    required this.copyLink,
    required this.client,
    this.style,
    this.entity,
    this.invitationKey,
    this.contactKey,
  }) : super(key: key);

  final String viewLink;
  final String copyLink;
  final ClientEntity? client;
  final PortalLinkStyle? style;

  /// For a document's invitation: the entity type (`invoice`, `quote`, …)
  /// and the invitation's key.
  final String? entity;
  final String? invitationKey;

  /// For a contact: the contact's key.
  final String? contactKey;

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalization.of(context);

    final viewLinkPressed = () {
      viewPortalAsContact(
        context,
        entity: entity,
        invitationKey: invitationKey,
        contactKey: contactKey,
        fallbackUrl: legacyPortalUrl(viewLink, clientHash: client?.clientHash),
      );
    };

    final copyLinkPressed = () {
      Clipboard.setData(ClipboardData(text: copyLink));
      showToast(localization!.copiedToClipboard.replaceFirst(':value ', ''));
    };

    if (style == PortalLinkStyle.dropdown) {
      return PopupMenuButton<String>(
        itemBuilder: (BuildContext context) => [
          PopupMenuItem(
            child: IconText(
              text: localization!.viewPortal,
              icon: Icons.open_in_new,
            ),
            value: localization.viewPortal,
          ),
          PopupMenuItem(
            child: IconText(text: localization.copyLink, icon: Icons.copy),
            value: localization.copyLink,
          ),
        ],
        onSelected: (value) {
          if (value == localization!.viewPortal) {
            viewLinkPressed();
          } else {
            copyLinkPressed();
          }
        },
      );
    } else {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: viewLinkPressed,
              child: Text(
                localization!.viewPortal,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
          SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: copyLinkPressed,
              child: Text(
                localization.copyLink,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      );
    }
  }
}
