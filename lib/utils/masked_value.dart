// Flutter imports:
import 'package:flutter/services.dart';

/// Whether [value] is the row of asterisks the server sends in place of a
/// saved value. Sent back as it is, the server keeps the value it has.
bool isMaskedValue(String? value) =>
    RegExp(r'^\*{8,}$').hasMatch((value ?? '').trim());

/// The settings the server sends a masked value for.
const kMaskedSettings = [
  'postmark_secret',
  'mailgun_secret',
  'brevo_secret',
  'ses_secret_key',
  'ses_access_key',
];

/// The settings of a group or a client, ready to send. Only the company's own
/// masked values are swapped for the saved ones, at these levels a masked value
/// would be saved as it is: it's left out, so the level above is used.
Map<String, dynamic> withoutMaskedSettings(Map settings) => <String, dynamic>{
  for (final entry in settings.entries)
    if (!kMaskedSettings.contains(entry.key) ||
        !isMaskedValue('${entry.value ?? ''}'))
      '${entry.key}': entry.value,
};

/// Any edit to a masked value replaces all of it: what's typed or pasted takes
/// its place, and deleting any of it clears the field.
class MaskedValueFormatter extends TextInputFormatter {
  const MaskedValueFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!isMaskedValue(oldValue.text) || newValue.text == oldValue.text) {
      return newValue;
    }

    // All of it replaced at once, wherever the cursor was, as a password
    // manager does.
    if (!newValue.text.contains('*')) {
      return newValue;
    }

    final selection = oldValue.selection;
    final start = selection.isValid ? selection.start : oldValue.text.length;
    final selected = selection.isValid ? selection.end - selection.start : 0;
    final length = newValue.text.length - (oldValue.text.length - selected);

    final text = length <= 0
        ? ''
        : start + length <= newValue.text.length
        ? newValue.text.substring(start, start + length)
        : newValue.text.replaceAll('*', '');

    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The fields of a form whose real value has been loaded in place of the
/// masked one. The form keeps the masked value until the real one is edited,
/// so showing it isn't a change. [T] identifies a field.
class RevealedValues<T extends Object> {
  final _masks = <T, String>{};
  final _values = <T, String>{};

  void reveal(T field, {required String mask, required String value}) {
    _masks[field] = mask;
    _values[field] = value;
  }

  void hide(T field) {
    _masks.remove(field);
    _values.remove(field);
  }

  /// What the field shows for the [stored] value.
  String toText(T field, String stored) =>
      isMaskedValue(stored) ? _values[field] ?? stored : stored;

  /// What the form stores for the [text] of the field.
  String toStored(T field, String text) =>
      _values[field] == text ? _masks[field]! : text;

  bool isRevealed(T field, String text) => _values[field] == text;

  String? maskOf(T field) => _masks[field];
}
