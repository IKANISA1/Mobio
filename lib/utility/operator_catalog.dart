import 'dart:convert';

import 'package:mobi_app/utility/models.dart';

enum OperatorMenuKind { wallet, guidedTransfer }

final class OperatorMenu {
  const OperatorMenu._(
    this.country,
    this.operator,
    this.brand,
    this.code,
    this.source,
    this.kind,
  );

  final String country, operator, brand, code;
  final Uri source;
  final OperatorMenuKind kind;
}

final class OperatorCatalog {
  const OperatorCatalog._(this._countries);

  final Map<String, List<OperatorMenu>> _countries;

  List<OperatorMenu> forCountry(String country) =>
      _countries[country] ?? const [];

  factory OperatorCatalog.parse(String json) {
    final root = jsonDecode(json);
    if (root is! Map<String, dynamic> ||
        root['basis'] != 'operator_documented_not_tested_on_device' ||
        root['operators'] is! List) {
      throw const FormatException('Invalid carrier catalog.');
    }
    final countries = <String, List<OperatorMenu>>{};
    for (final row in root['operators'] as List) {
      if (row case {
        'iso': final String country,
        'operator': final String operator,
        'brand': final String brand,
        'menu': final String code,
        'source': final String link,
        'kind': final String rawKind,
      }) {
        final source = Uri.tryParse(link);
        final kind = switch (rawKind) {
          'wallet_menu' => OperatorMenuKind.wallet,
          'guided_transfer_menu' => OperatorMenuKind.guidedTransfer,
          _ => null,
        };
        if (africa.containsKey(country) &&
            operator.trim().isNotEmpty &&
            brand.trim().isNotEmpty &&
            ussdCode(code) == code &&
            kind != null &&
            source != null &&
            source.scheme == 'https' &&
            source.host.isNotEmpty &&
            source.userInfo.isEmpty &&
            row.length == 6) {
          (countries[country] ??= []).add(
            OperatorMenu._(country, operator, brand, code, source, kind),
          );
          continue;
        }
      }
      throw const FormatException('Invalid carrier reference.');
    }
    return OperatorCatalog._(
      Map.unmodifiable({
        for (final entry in countries.entries)
          entry.key: List<OperatorMenu>.unmodifiable(entry.value),
      }),
    );
  }
}
