import 'package:flutter_test/flutter_test.dart';

import 'package:invoiceninja_flutter/ui/app/beta_promo/beta_promo_strings.dart';
import 'package:invoiceninja_flutter/ui/app/beta_promo/move_support.dart';

final _sunset = DateTime(2027, 7, 1);

bool _isDue(DateTime now, DateTime? lastShown) =>
    isMovePromptDue(now: now, lastShown: lastShown, sunset: _sunset);

void main() {
  test('support ends at the start of the day itself', () {
    bool isPast(DateTime now) => isPastSunset(now: now, sunset: _sunset);

    expect(isPast(DateTime(2027, 6, 30, 23, 59)), isFalse);
    expect(isPast(DateTime(2027, 7, 1)), isTrue);
    expect(isPast(DateTime(2027, 7, 2)), isTrue);
    expect(isPast(DateTime(2030)), isTrue);
  });

  test('the first launch after the sunset always says support has ended', () {
    // Shown the day before, a week would otherwise have to pass
    expect(_isDue(DateTime(2027, 7, 2), DateTime(2027, 6, 30)), isTrue);
    expect(_isDue(DateTime(2027, 7, 4), DateTime(2027, 6, 30)), isTrue);
  });

  test('and then once a week, for as long as the app is used', () {
    final shown = DateTime(2027, 7, 2, 9);

    expect(_isDue(DateTime(2027, 7, 2, 18), shown), isFalse);
    expect(_isDue(DateTime(2027, 7, 8), shown), isFalse);
    expect(_isDue(DateTime(2027, 7, 9), shown), isTrue);
    expect(_isDue(DateTime(2028, 1, 1), DateTime(2027, 12, 25)), isTrue);
  });

  test('before the sunset it is monthly, then weekly, then daily', () {
    expect(_isDue(DateTime(2027, 2, 1), null), isTrue);
    expect(_isDue(DateTime(2027, 2, 20), DateTime(2027, 2, 1)), isFalse);
    expect(_isDue(DateTime(2027, 6, 14), DateTime(2027, 6, 7)), isTrue);
    expect(_isDue(DateTime(2027, 6, 28), DateTime(2027, 6, 27)), isTrue);
  });

  test('every language has the whole copy, and names the date', () {
    for (final locale in ['en', 'de', 'fr', 'es', 'it', 'nl', 'pt_BR']) {
      final strings = BetaPromoStrings(locale);

      expect(strings.sourceLocale, locale);
      expect(strings.get(BetaStr.endedBody), contains(':date'));
      expect(strings.get(BetaStr.bothBody), contains(':date'));
    }
  });
}
