import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/utils/masked_value.dart';

const _mask = '**********';

String _edit(String before, TextSelection selection, String after) =>
    const MaskedValueFormatter()
        .formatEditUpdate(
          TextEditingValue(text: before, selection: selection),
          TextEditingValue(text: after),
        )
        .text;

void main() {
  test('a mask is eight asterisks or more, and nothing else', () {
    expect(isMaskedValue('********'), isTrue);
    expect(isMaskedValue(_mask), isTrue);
    expect(isMaskedValue('*******'), isFalse);
    expect(isMaskedValue('**********a'), isFalse);
    expect(isMaskedValue(''), isFalse);
    expect(isMaskedValue(null), isFalse);
  });

  group('MaskedValueFormatter', () {
    const atEnd = TextSelection.collapsed(offset: 10);
    const all = TextSelection(baseOffset: 0, extentOffset: 10);

    test('typing or pasting takes the place of the whole mask', () {
      expect(_edit(_mask, atEnd, '${_mask}a'), 'a');
      expect(_edit(_mask, atEnd, '${_mask}key-1'), 'key-1');
      expect(
        _edit(_mask, const TextSelection.collapsed(offset: 0), 'a$_mask'),
        'a',
      );
      expect(
        _edit(_mask, const TextSelection.collapsed(offset: 4), '****ab******'),
        'ab',
      );
    });

    test('a password manager can put a whole value in', () {
      for (final value in ['hunter2', 'hunter2hunter2']) {
        expect(_edit(_mask, atEnd, value), value);
        expect(
          _edit(_mask, const TextSelection.collapsed(offset: 0), value),
          value,
        );
      }
    });

    test('a pasted value keeps its own asterisks', () {
      expect(_edit(_mask, all, 'a*b'), 'a*b');
      expect(_edit(_mask, atEnd, '${_mask}a*b'), 'a*b');
    });

    test('deleting any of the mask clears the field', () {
      expect(_edit(_mask, atEnd, '*********'), '');
      expect(_edit(_mask, all, ''), '');
    });

    test('any other value is left alone', () {
      expect(
        _edit('abc', const TextSelection.collapsed(offset: 3), 'ab'),
        'ab',
      );
      expect(_edit('', const TextSelection.collapsed(offset: 0), 'a'), 'a');
    });
  });

  test('showing the real value stores the mask, until it is edited', () {
    final values = RevealedValues<String>();
    expect(values.toStored('key', _mask), _mask);

    values.reveal('key', mask: _mask, value: 'real');
    expect(values.toStored('key', 'real'), _mask);
    expect(values.toText('key', _mask), 'real');
    expect(values.toStored('key', 'real2'), 'real2');
    expect(values.toText('key', 'real2'), 'real2');
    expect(values.toStored('other', 'real'), 'real');

    values.hide('key');
    expect(values.toStored('key', 'real'), 'real');
    expect(values.toText('key', _mask), _mask);
  });
}
