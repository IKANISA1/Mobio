import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/models.dart';

void main() {
  test(
    'there is no forced country and all 54 African UN members are supported',
    () {
      expect(const UtilitySettings().country, isNull);
      expect(africa.length, 54);
      expect(
        africa.keys,
        containsAll(['DZ', 'CI', 'EG', 'KE', 'NG', 'RW', 'ZA']),
      );
    },
  );
  test(
    'supports offering and looking simultaneously and retains regular or one-off',
    () {
      for (final mode in DriverMode.values) {
        final original = UtilitySettings(
          country: 'KE',
          passenger: true,
          driver: true,
          driverMode: mode,
          whatsapp: '+254712345678',
          money: '00423',
          ussd: '*334#',
        );
        final saved = UtilitySettings.parse(original.encode());
        expect(saved.driver && saved.passenger, isTrue);
        expect(saved.driverMode, mode);
        expect(saved.money, '00423');
      }
    },
  );
  test(
    'number format alone is checked; WhatsApp uses explicit international digits',
    () {
      expect(
        whatsappLink('+233 (24) 123 4567').toString(),
        'https://wa.me/233241234567',
      );
      expect(internationalNumber('0788123456'), isNull);
      expect(internationalNumber('+23324?text=abc'), isNull);
      expect(mobileMoneyId('00-142'), '00142');
    },
  );
  test(
    'accepts only simple numeric USSD; rejects templates, MMI and URI injection',
    () {
      expect(ussdCode(' *182*8*1# '), '*182*8*1#');
      expect(ussdCode('#144#'), '#144#');
      for (final maliciousOrInvalid in [
        '*182*XXXXXXXX#',
        '*#06#',
        '**21*012#',
        '##21#',
        '#21#',
        '#144#8#',
        '*100%23',
        '*100#?a=x',
        '*12**3#',
        'tel:*100#',
        '*100#\n*200#',
      ]) {
        expect(
          ussdCode(maliciousOrInvalid),
          isNull,
          reason: maliciousOrInvalid,
        );
      }
    },
  );
  test('bundled menu catalog has only source-documented references', () {
    final source =
        jsonDecode(
              File('assets/utility/operator_menus.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    final records = (source['operators'] as List).cast<Map<String, dynamic>>();
    final isos = records.map((r) => r['iso']).toSet();
    expect(source['basis'], 'operator_documented_not_tested_on_device');
    expect(records.length, 33);
    expect(isos.length, 32);
    expect(africa.keys, containsAll(isos));
    expect(File('assets/utility/momo_worksheet.json').existsSync(), isFalse);
    for (final row in records) {
      expect(row, isNot(contains('phoneExample')));
      expect(row, isNot(contains('merchantExample')));
      expect(row['source'], startsWith('https://'));
      expect(ussdCode(row['menu'] as String), row['menu']);
    }
    expect(records.firstWhere((r) => r['iso'] == 'RW')['menu'], '*182#');
    expect(records.firstWhere((r) => r['iso'] == 'ML')['menu'], '#144#');
  });
}
