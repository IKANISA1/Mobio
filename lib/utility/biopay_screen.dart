import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobi_app/utility/biopay.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/operator_catalog.dart';
import 'package:url_launcher/url_launcher.dart';

class BioPayScreen extends StatefulWidget {
  const BioPayScreen({
    super.key,
    required this.request,
    required this.settings,
    required this.directory,
    required this.requestOrigin,
  });
  final bool request;
  final UtilitySettings settings;
  final Future<PaymentDirectory> directory;
  final Uri? requestOrigin;

  @override
  State<BioPayScreen> createState() => _BioPayScreenState();
}

class _BioPayScreenState extends State<BioPayScreen> {
  final form = GlobalKey<FormState>();
  final number = TextEditingController();
  final own = TextEditingController();
  final amount = TextEditingController();
  String? name, country;
  OperatorMenu? operator;
  bool review = false, picking = false, sharing = false;
  bool get request => widget.request;

  @override
  void initState() {
    super.initState();
    country = widget.settings.country;
    own.text = country == null
        ? ''
        : internationalNumber(widget.settings.money) ?? '';
  }

  @override
  void dispose() {
    number.dispose();
    amount.dispose();
    own.dispose();
    super.dispose();
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void selectCountry(String? next) {
    if (next == country) return;
    setState(() {
      country = next;
      operator = null;
      amount.clear();
      if (next == widget.settings.country) {
        own.text = internationalNumber(widget.settings.money) ?? '';
      } else {
        own.clear();
      }
    });
  }

  Future<void> pick() async {
    if (picking) return;
    setState(() => picking = true);
    try {
      final contact = await bioPayChannel.invokeMapMethod<String, String>(
        'pickPhone',
      );
      if (!mounted || contact == null) return;
      final picked = paymentPhone(contact['number'] ?? '');
      if (picked == null) {
        notice('That number could not be used. Choose or type another.');
        return;
      }
      final label = contact['name']?.trim() ?? '';
      setState(() {
        number.text = picked;
        name = label.isEmpty
            ? null
            : String.fromCharCodes(label.runes.take(80));
      });
    } on Exception {
      notice('Contacts could not open. You can type the number instead.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> copy(String value, String what) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      notice('$what copied.');
    } on Exception {
      notice('Could not copy. You can select the text instead.');
    }
  }

  Future<void> dial(OperatorMenu selected) async {
    if (sharing ||
        selected.country != country ||
        ussdCode(selected.code) == null) {
      return;
    }
    setState(() => sharing = true);
    try {
      final opened = await const MethodChannel(
        'mobio.utility/dialer',
      ).invokeMethod<bool>('open', {'code': selected.code});
      if (opened != true) {
        notice('Open Phone and enter the listed menu manually.');
      }
    } on Exception {
      notice('Open Phone and enter the listed menu manually.');
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  Future<void> share(String text, {Uri? whatsapp}) async {
    if (sharing) return;
    setState(() => sharing = true);
    try {
      final opened = whatsapp == null
          ? await bioPayChannel.invokeMethod<bool>('shareText', {'text': text})
          : await launchUrl(whatsapp, mode: LaunchMode.externalApplication);
      if (opened != true) {
        notice('Sharing is unavailable. Copy the request instead.');
      }
    } on Exception {
      notice('Sharing is unavailable. Copy the request instead.');
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  String? validateNumber(String? input) => paymentPhone(input ?? '') == null
      ? 'Enter a mobile number with or without an international prefix.'
      : null;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(request ? 'Request payment' : 'Pay a contact')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: FutureBuilder(
            future: widget.directory,
            builder: (context, result) {
              final directory = result.data;
              if (directory == null) {
                return result.hasError
                    ? const Center(
                        child: Text('The country directory could not open.'),
                      )
                    : const Center(child: CircularProgressIndicator());
              }
              final market = directory.countries[country];
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    review ? 'BioPay · ${market!.label}' : 'BioPay',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (review)
                    ...reviewWidgets(market!)
                  else
                    editFields(directory, market),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget editFields(PaymentDirectory directory, PaymentCountry? market) {
    final names = directory.countries.entries.toList()
      ..sort((a, b) => a.value.label.compareTo(b.value.label));
    final available = country == null
        ? const <OperatorMenu>[]
        : directory.operators(country!);
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: country,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Payment country'),
            items: [
              for (final item in names)
                DropdownMenuItem(
                  value: item.key,
                  child: Text(
                    item.value.label,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: selectCountry,
            validator: (chosen) =>
                chosen == null ? 'Choose the payment country.' : null,
          ),
          const SizedBox(height: 14),
          if (!request && market != null) ...[
            if (available.isEmpty)
              const Text(
                'No operator menu is verified for this country yet. You can still prepare the details.',
              )
            else
              DropdownButtonFormField<OperatorMenu>(
                key: ValueKey(country),
                initialValue: operator,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Your wallet operator',
                ),
                hint: const Text('Choose an operator or continue manually'),
                items: [
                  for (final row in available)
                    DropdownMenuItem(
                      value: row,
                      child: Text(
                        '${row.brand} · ${row.operator}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (next) => setState(() => operator = next),
              ),
            const SizedBox(height: 14),
          ],
          if (bioPayNative)
            OutlinedButton.icon(
              onPressed: picking ? null : pick,
              icon: const Icon(Icons.contact_phone_outlined),
              label: Text(name ?? 'Choose from contacts'),
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: number,
            keyboardType: TextInputType.phone,
            onChanged: (_) {
              if (name != null) setState(() => name = null);
            },
            decoration: InputDecoration(
              labelText: request
                  ? 'Payer’s mobile number'
                  : 'Recipient’s mobile number',
              helperText: request
                  ? 'Use + country code for a direct WhatsApp draft.'
                  : null,
              helperMaxLines: 2,
            ),
            validator: validateNumber,
          ),
          const SizedBox(height: 14),
          if (request) ...[
            TextFormField(
              controller: own,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Your receiving wallet number',
              ),
              validator: (value) {
                final wallet = paymentPhone(value ?? '');
                if (wallet == null) return validateNumber(value);
                return wallet == paymentPhone(number.text)
                    ? 'Use a different number from the payer.'
                    : null;
              },
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: amount,
            keyboardType: TextInputType.numberWithOptions(
              decimal: (market?.decimals ?? 0) > 0,
            ),
            decoration: InputDecoration(
              labelText: market == null
                  ? 'Amount'
                  : 'Amount in ${market.currency}',
            ),
            validator: (value) =>
                paymentAmount(value ?? '', market?.decimals ?? 0) == null
                ? 'Enter a positive amount in the selected currency.'
                : null,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () {
              if (!(form.currentState?.validate() ?? false) || market == null) {
                return;
              }
              FocusScope.of(context).unfocus();
              setState(() => review = true);
            },
            child: Text(request ? 'Review request' : 'Review payment'),
          ),
          const SizedBox(height: 10),
          const Text(
            'Mobio reads only the contact you choose. It does not save or upload contacts.',
          ),
        ],
      ),
    );
  }

  List<Widget> reviewWidgets(PaymentCountry market) {
    final selected = paymentPhone(number.text)!;
    final value = paymentAmount(amount.text, market.decimals)!;
    final payee = request ? paymentPhone(own.text)! : selected;
    final link = request
        ? paymentRequestLink(
            widget.requestOrigin,
            country!,
            payee,
            value,
            market,
          )
        : null;
    final text = request
        ? paymentRequestMessage(payee, value, market, link)
        : '';
    final whatsapp = request ? payerWhatsAppLink(selected, text) : null;
    final menu = operator;
    return [
      Text(
        '$value ${market.currency}',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 10),
      if (request) ...[
        Text('Ask ${name ?? selected} to pay.'),
        Text('Your receiving wallet: $payee'),
        const SizedBox(height: 12),
        Text(
          link == null
              ? 'The online request page is not available in this build. You can still share payment instructions.'
              : 'Anyone with the link can see your receiving number and the amount. The payer’s contact details are not in the link.',
        ),
        const SizedBox(height: 12),
        if (bioPayNative)
          FilledButton.icon(
            onPressed: sharing ? null : () => share(text),
            icon: const Icon(Icons.share_outlined),
            label: Text(
              link == null ? 'Share instructions' : 'Share payment link',
            ),
          ),
        if (whatsapp != null)
          OutlinedButton(
            onPressed: sharing ? null : () => share(text, whatsapp: whatsapp),
            child: const Text('Open WhatsApp draft'),
          )
        else
          const Text(
            'For a direct WhatsApp draft, edit the payer’s number to include the country code.',
          ),
        TextButton(
          onPressed: () => copy(
            link?.toString() ?? text,
            link == null ? 'Instructions' : 'Link',
          ),
          child: Text(link == null ? 'Copy instructions' : 'Copy payment link'),
        ),
      ] else ...[
        Text('Recipient: ${name == null ? payee : '$name · $payee'}'),
        const SizedBox(height: 12),
        Text(
          menu == null
              ? 'Open your operator’s mobile money menu or wallet app yourself and enter the details shown.'
              : 'Use ${menu.brand} on the correct SIM. Open ${menu.code} and follow the operator’s prompts to enter the number and amount.',
        ),
        const SizedBox(height: 12),
        if (menu != null)
          if (bioPayCanDial)
            FilledButton(
              onPressed: sharing ? null : () => dial(menu),
              child: const Text('Pay · open wallet dialer'),
            )
          else
            OutlinedButton(
              onPressed: () => copy(menu.code, 'Wallet menu'),
              child: const Text('Copy wallet menu'),
            ),
        Wrap(
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => copy(payee, 'Number'),
              child: const Text('Copy number'),
            ),
            TextButton(
              onPressed: () => copy(value, 'Amount'),
              child: const Text('Copy amount'),
            ),
          ],
        ),
      ],
      TextButton(
        onPressed: sharing ? null : () => setState(() => review = false),
        child: const Text('Edit details'),
      ),
      const SizedBox(height: 6),
      const Text(
        'Confirm the number, amount and currency with your operator. Mobio does not send or confirm money. Never share your PIN.',
      ),
    ];
  }
}
