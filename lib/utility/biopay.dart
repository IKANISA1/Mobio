import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/operator_catalog.dart';

const bioPayChannel = MethodChannel('mobio.utility/biopay');
bool get bioPayNative =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
bool get bioPayCanDial =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

typedef PaymentCountry = ({String label, String currency, int decimals});

// A single offline database shared by both flows. Country availability is
// independent of whether an operator's USSD menu has been evidenced.
final class PaymentDirectory {
  const PaymentDirectory._(this.countries, this.catalog);
  final Map<String, PaymentCountry> countries;
  final OperatorCatalog? catalog;
  List<OperatorMenu> operators(String country) =>
      catalog?.forCountry(country) ?? const [];

  static Future<PaymentDirectory> load(Future<OperatorCatalog> source) async {
    final possibleCatalog = source.then<OperatorCatalog?>(
      (catalog) => catalog,
      onError: (Object _, StackTrace _) => null,
    );
    final metadata = await rootBundle.loadString(
      'assets/utility/payment_countries.json',
    );
    // Manual number entry and sharing do not require an operator menu.
    return parse(metadata, await possibleCatalog);
  }

  static PaymentDirectory parse(String json, OperatorCatalog? catalog) {
    final raw = jsonDecode(json);
    if (raw is! Map<String, dynamic> || raw.length != africa.length) {
      throw const FormatException('Invalid payment countries.');
    }
    final countries = <String, PaymentCountry>{};
    for (final entry in africa.entries) {
      final row = raw[entry.key];
      if (row
          case {
            'label': final String label,
            'currency': final String currency,
            'decimals': final int decimals,
          }
          when label == entry.value &&
              RegExp(r'^[A-Z]{3}$').hasMatch(currency) &&
              decimals >= 0 &&
              decimals <= 3) {
        countries[entry.key] = (
          label: label,
          currency: currency,
          decimals: decimals,
        );
      } else {
        throw const FormatException('Invalid payment country.');
      }
    }
    return PaymentDirectory._(Map.unmodifiable(countries), catalog);
  }
}

/// Syntax only: keep the number's chosen format. National numbering, wallet
/// ownership and network cannot be inferred reliably from the input.
String? paymentPhone(String input) {
  final number = input.trim().replaceAll(RegExp(r'[ ()\-\u00a0\u202f]'), '');
  return internationalNumber(number) ??
      (RegExp(r'^[0-9]{6,14}$').hasMatch(number) ? number : null);
}

/// An exact positive decimal string, never binary floating-point money.
String? paymentAmount(String input, int decimals) {
  final value = input.trim();
  if (decimals < 0 || decimals > 3) return null;
  final parts = decimals == 0 ? '' : '(?:\\.[0-9]{1,$decimals})?';
  if (!RegExp(r'^(?:0|[1-9][0-9]{0,8})' + parts + r'$').hasMatch(value) ||
      !RegExp(r'[1-9]').hasMatch(value)) {
    return null;
  }
  return value;
}

Uri? paymentRequestOrigin(String value) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasQuery ||
      uri.hasFragment ||
      !['', '/'].contains(uri.path) ||
      !RegExp(r'^[a-z0-9-]+(?:\.[a-z0-9-]+)+$').hasMatch(uri.host)) {
    return null;
  }
  return uri;
}

Uri? paymentRequestLink(
  Uri? origin,
  String country,
  String payee,
  String amount,
  PaymentCountry market,
) {
  if (origin == null ||
      paymentRequestOrigin(origin.toString()) == null ||
      africa[country] != market.label ||
      paymentPhone(payee) != payee ||
      paymentAmount(amount, market.decimals) != amount) {
    return null;
  }
  // The payer, contact name and operator command never enter the link.
  return origin.replace(
    path: '/momo-request/',
    fragment: Uri(
      queryParameters: {
        'v': '2',
        'cc': country,
        'cur': market.currency,
        'to': payee,
        'amount': amount,
      },
    ).query,
  );
}

String paymentRequestMessage(
  String payee,
  String amount,
  PaymentCountry market,
  Uri? link,
) =>
    'Mobio payment request: $amount ${market.currency} to $payee '
    '(${market.label}). Verify this request with me, then use your mobile '
    'money wallet. Mobio does not process payments.'
    '${link == null ? '' : '\n$link'}';

Uri? payerWhatsAppLink(String payer, String message) {
  final number = internationalNumber(payer);
  return number == null
      ? null
      : Uri.https('wa.me', '/${number.substring(1)}', {'text': message});
}
