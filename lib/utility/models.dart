import 'dart:convert';

enum DriverMode { regular, oneOff }

String? internationalNumber(String input) {
  final value = input.trim().replaceAll(RegExp(r'[ ()-]'), '');
  return RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(value) ? value : null;
}

String? mobileMoneyId(String input) {
  final value = input.trim().replaceAll(RegExp(r'[ ()-]'), '');
  return RegExp(r'^\+?[0-9]{2,20}$').hasMatch(value) ? value : null;
}

String? ussdCode(String input) {
  final value = input.trim();
  // Accept star-led USSD or a simple hash-led carrier menu, e.g. #144#.
  return value.length <= 48 &&
          RegExp(
            r'^(?:\*[0-9]+(?:\*[0-9]+)*|#[0-9]{3,6}(?:\*[0-9]+)*)#$',
          ).hasMatch(value)
      ? value
      : null;
}

Uri whatsappLink(String input) {
  final number = internationalNumber(input);
  if (number == null) {
    throw const FormatException('Use an international number.');
  }
  return Uri.https('wa.me', '/${number.substring(1)}');
}

const africa = <String, String>{
  'DZ': 'Algeria',
  'AO': 'Angola',
  'BJ': 'Benin',
  'BW': 'Botswana',
  'BF': 'Burkina Faso',
  'BI': 'Burundi',
  'CV': 'Cabo Verde',
  'CM': 'Cameroon',
  'CF': 'Central African Republic',
  'TD': 'Chad',
  'KM': 'Comoros',
  'CG': 'Congo (Brazzaville)',
  'CD': 'Congo (Kinshasa)',
  'CI': 'Côte d’Ivoire',
  'DJ': 'Djibouti',
  'EG': 'Egypt',
  'GQ': 'Equatorial Guinea',
  'ER': 'Eritrea',
  'SZ': 'Eswatini',
  'ET': 'Ethiopia',
  'GA': 'Gabon',
  'GM': 'Gambia',
  'GH': 'Ghana',
  'GN': 'Guinea',
  'GW': 'Guinea-Bissau',
  'KE': 'Kenya',
  'LS': 'Lesotho',
  'LR': 'Liberia',
  'LY': 'Libya',
  'MG': 'Madagascar',
  'MW': 'Malawi',
  'ML': 'Mali',
  'MR': 'Mauritania',
  'MU': 'Mauritius',
  'MA': 'Morocco',
  'MZ': 'Mozambique',
  'NA': 'Namibia',
  'NE': 'Niger',
  'NG': 'Nigeria',
  'RW': 'Rwanda',
  'ST': 'São Tomé and Príncipe',
  'SN': 'Senegal',
  'SC': 'Seychelles',
  'SL': 'Sierra Leone',
  'SO': 'Somalia',
  'ZA': 'South Africa',
  'SS': 'South Sudan',
  'SD': 'Sudan',
  'TZ': 'Tanzania',
  'TG': 'Togo',
  'TN': 'Tunisia',
  'UG': 'Uganda',
  'ZM': 'Zambia',
  'ZW': 'Zimbabwe',
};

class UtilitySettings {
  const UtilitySettings({
    this.country,
    this.whatsapp = '',
    this.money = '',
    this.ussd = '',
    this.driver = false,
    this.passenger = false,
    this.driverMode = DriverMode.oneOff,
  });
  final String? country;
  final String whatsapp;
  final String money;
  final String ussd;
  final bool driver;
  final bool passenger;
  final DriverMode driverMode;

  factory UtilitySettings.parse(String? text) {
    if (text == null) return const UtilitySettings();
    try {
      final row = jsonDecode(text) as Map<String, dynamic>;
      final c = row['country'];
      return UtilitySettings(
        country: africa.containsKey(c) ? c as String : null,
        whatsapp: internationalNumber(row['whatsapp'] as String? ?? '') ?? '',
        money: mobileMoneyId(row['money'] as String? ?? '') ?? '',
        ussd: ussdCode(row['ussd'] as String? ?? '') ?? '',
        driver: row['driver'] == true,
        passenger: row['passenger'] == true,
        driverMode: row['driverMode'] == 'regular'
            ? DriverMode.regular
            : DriverMode.oneOff,
      );
    } on FormatException {
      return const UtilitySettings();
    } on TypeError {
      return const UtilitySettings();
    }
  }

  String encode() => jsonEncode({
    'country': country,
    'whatsapp': whatsapp,
    'money': money,
    'ussd': ussd,
    'driver': driver,
    'passenger': passenger,
    'driverMode': driverMode.name,
  });
}
