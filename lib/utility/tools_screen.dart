import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/operator_catalog.dart';

/// Renders device-local shortcuts and the carrier reference for the chosen country.
class UtilityToolsScreen extends StatelessWidget {
  const UtilityToolsScreen({
    super.key,
    required this.settings,
    required this.data,
    required this.openSetup,
    required this.copy,
    required this.dial,
    required this.openBioPay,
  });

  final UtilitySettings settings;
  final Future<OperatorCatalog> data;
  final VoidCallback openSetup;
  final Future<void> Function(String) copy;
  final Future<void> Function() dial;
  final void Function(bool request) openBioPay;

  Widget bioPayCard() => Card(
    child: Column(
      children: [
        const ListTile(
          title: Text('BioPay'),
          subtitle: Text('Mobile money'),
          leading: Icon(Icons.account_balance_wallet_outlined),
        ),
        ListTile(
          title: const Text('Pay a contact'),
          leading: const Icon(Icons.arrow_outward),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openBioPay(false),
        ),
        ListTile(
          title: const Text('Request payment'),
          leading: const Icon(Icons.call_received),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openBioPay(true),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final selected = settings.country;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          settings.country == null
              ? 'Your mobility toolkit'
              : africa[settings.country]!,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: openSetup,
          child: const Text('Set up country and shortcuts'),
        ),
        if (selected != null) bioPayCard(),
        ListTile(
          title: const Text('WhatsApp'),
          subtitle: Text(
            settings.whatsapp.isEmpty
                ? 'Add your number in Setup.'
                : settings.whatsapp,
          ),
          trailing: settings.whatsapp.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Copy my WhatsApp link',
                  icon: const Icon(Icons.link),
                  onPressed: () =>
                      copy(whatsappLink(settings.whatsapp).toString()),
                ),
        ),
        ListTile(
          title: const Text('Mobile money number or merchant ID'),
          subtitle: Text(
            settings.money.isEmpty
                ? 'Add your number or ID in Setup.'
                : settings.money,
          ),
          trailing: settings.money.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Copy mobile money ID',
                  icon: const Icon(Icons.copy),
                  onPressed: () => copy(settings.money),
                ),
        ),
        ListTile(
          title: const Text('Your USSD shortcut'),
          subtitle: Text(
            settings.ussd.isEmpty
                ? 'Add your operator’s code in Setup.'
                : settings.ussd,
          ),
          trailing: settings.ussd.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Copy USSD code',
                  icon: const Icon(Icons.copy),
                  onPressed: () => copy(settings.ussd),
                ),
        ),
        if (settings.ussd.isNotEmpty &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android)
          FilledButton(onPressed: dial, child: const Text('Open in dialer')),
        if (selected == null) bioPayCard(),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Mobio does not send money, verify numbers or ask for a PIN. Confirm the recipient and amount with your operator.',
          ),
        ),
        if (selected != null)
          FutureBuilder(
            future: data,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text(
                  'Could not load carrier references. Manual entry still works.',
                );
              }
              if (!snapshot.hasData) return const SizedBox.shrink();
              final rows = snapshot.data!.forCountry(selected);
              if (rows.isEmpty) {
                return const Text(
                  'No carrier-sourced menu listed for this country. Manual entry still works.',
                );
              }
              return ExpansionTile(
                title: const Text('Operator reference'),
                subtitle: const Text(
                  'Operator-published menus only. Check the SIM and follow the operator’s prompts.',
                ),
                children: rows
                    .map(
                      (row) => ListTile(
                        title: Text('${row.brand} · ${row.operator}'),
                        subtitle: Text(
                          row.kind == OperatorMenuKind.guidedTransfer
                              ? 'Guided transfer menu: ${row.code}'
                              : 'Wallet menu: ${row.code}',
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
      ],
    );
  }
}
