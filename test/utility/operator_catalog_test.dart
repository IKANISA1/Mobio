import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/operator_catalog.dart';

Map<String, dynamic> catalogJson() =>
    jsonDecode(File('assets/utility/operator_menus.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('catalog indexes documented menus and keeps its results read-only', () {
    final catalog = OperatorCatalog.parse(jsonEncode(catalogJson()));
    expect(catalog.forCountry('RW').map((row) => row.code).toSet(), {'*182#'});
    expect(
      catalog.forCountry('TG').map((row) => row.code),
      containsAll(['*155#', '*145*1#']),
    );
    expect(catalog.forCountry('KM').single.code, '#444*1*2#');
    expect(catalog.forCountry('XX'), isEmpty);
    expect(() => catalog.forCountry('RW').clear(), throwsUnsupportedError);
  });

  test(
    'catalog rejects undocumented kinds, unsafe sources and extra fields',
    () {
      for (final override in [
        {'kind': 'payment_template'},
        {'source': 'http://example.test/'},
        {'source': 'https://user@example.test/'},
        {'iso': 'XX'},
        {'menu': '*100*WRONG#'},
        {'merchantExample': '100'},
      ]) {
        final blob = catalogJson();
        ((blob['operators'] as List).first as Map<String, dynamic>).addAll(
          override,
        );
        expect(
          () => OperatorCatalog.parse(jsonEncode(blob)),
          throwsFormatException,
          reason: override.keys.single,
        );
      }
    },
  );
}
