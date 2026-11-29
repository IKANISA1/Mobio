import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobi_app/utility/biopay.dart';
import 'package:mobi_app/utility/biopay_screen.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:mobi_app/utility/device_data.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/operator_catalog.dart';
import 'package:mobi_app/utility/ride_board_screen.dart';
import 'package:mobi_app/utility/tools_screen.dart';
import 'package:mobi_design_system/mobi_design_system.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _UtilityTab { tools, rides, setup }

class MobioUtility extends StatelessWidget {
  const MobioUtility({
    super.key,
    required this.connectBoard,
    this.rideBoardEnabled = false,
    this.bioPayRequestOrigin = const String.fromEnvironment(
      'MOBIO_PAYMENT_REQUEST_ORIGIN',
    ),
    this.loadLocal,
    this.loadPaymentDirectory,
    this.saveLocal,
  });
  final Future<RideBoard?> Function() connectBoard;
  final bool rideBoardEnabled;
  final String bioPayRequestOrigin;
  final Future<String?> Function()? loadLocal;
  final Future<PaymentDirectory> Function()? loadPaymentDirectory;
  final Future<void> Function(String)? saveLocal;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Mobio',
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    home: _Home(
      connectBoard: connectBoard,
      rideBoardEnabled: rideBoardEnabled,
      bioPayRequestOrigin: paymentRequestOrigin(bioPayRequestOrigin),
      loadLocal: loadLocal,
      loadPaymentDirectory: loadPaymentDirectory,
      saveLocal: saveLocal,
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home({
    required this.connectBoard,
    required this.rideBoardEnabled,
    required this.bioPayRequestOrigin,
    this.loadLocal,
    this.loadPaymentDirectory,
    this.saveLocal,
  });
  final Future<RideBoard?> Function() connectBoard;
  final bool rideBoardEnabled;
  final Uri? bioPayRequestOrigin;
  final Future<String?> Function()? loadLocal;
  final Future<PaymentDirectory> Function()? loadPaymentDirectory;
  final Future<void> Function(String)? saveLocal;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  static const settingsKey = 'mobio.utility.settings.v1';
  late final storage = SharedPreferencesAsync();
  final whatsapp = TextEditingController();
  final money = TextEditingController();
  final ussd = TextEditingController();
  final form = GlobalKey<FormState>();
  late final Future<UtilitySettings> saved;
  late final Future<OperatorCatalog> data;
  late final Future<PaymentDirectory> paymentData =
      widget.loadPaymentDirectory?.call() ?? PaymentDirectory.load(data);
  Future<RideBoard?>? board;
  bool boardRetrying = false;
  final countries = africa.entries.toList()
    ..sort((a, b) => a.value.compareTo(b.value));
  UtilitySettings settings = const UtilitySettings();
  String? country;
  bool driver = false, passenger = false, saving = false;
  DriverMode mode = DriverMode.oneOff;
  _UtilityTab tab = _UtilityTab.tools;
  List<_UtilityTab> get tabs => [
    _UtilityTab.tools,
    if (widget.rideBoardEnabled) _UtilityTab.rides,
    _UtilityTab.setup,
  ];
  bool restored = false;

  Future<UtilitySettings> restore() async {
    try {
      final loader = widget.loadLocal;
      return UtilitySettings.parse(
        await (loader == null ? storage.getString(settingsKey) : loader()),
      );
    } on Exception {
      return const UtilitySettings();
    }
  }

  void setSettings(UtilitySettings next) {
    settings = next;
    country = next.country;
    driver = next.driver;
    passenger = next.passenger;
    mode = next.driverMode;
    whatsapp.text = next.whatsapp;
    money.text = next.money;
    ussd.text = next.ussd;
  }

  @override
  void initState() {
    super.initState();
    saved = restore().then((next) {
      if (mounted) {
        setState(() {
          setSettings(next);
          restored = true;
        });
      }
      return next;
    });
    data = rootBundle
        .loadString('assets/utility/operator_menus.json')
        .then(OperatorCatalog.parse);
    // The catalog may finish before Tools renders, so attach an error
    // listener immediately without hiding the error from its FutureBuilder.
    data.ignore();
  }

  @override
  void dispose() {
    whatsapp.dispose();
    money.dispose();
    ussd.dispose();
    super.dispose();
  }

  void message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> save() async {
    if (saving || !(form.currentState?.validate() ?? false)) return;
    final next = UtilitySettings(
      country: country,
      driver: driver,
      passenger: passenger,
      driverMode: mode,
      whatsapp: internationalNumber(whatsapp.text) ?? '',
      money: mobileMoneyId(money.text) ?? '',
      ussd: ussdCode(ussd.text) ?? '',
    );
    setState(() => saving = true);
    try {
      final saver = widget.saveLocal;
      if (saver == null) {
        await storage.setString(settingsKey, next.encode());
      } else {
        await saver(next.encode());
      }
      if (!mounted) return;
      setState(() => setSettings(next));
      message('Saved on this device.');
    } on Exception {
      message('Could not save on this device.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> manageDeviceData() async {
    if (saving) return;
    final clear = await showDialog<bool>(
      context: context,
      builder: (_) => const DeviceDataDialog(),
    );
    if (clear != true || !mounted || saving) return;
    setState(() => saving = true);
    try {
      final saver = widget.saveLocal;
      if (saver == null) {
        await storage.remove(settingsKey);
      } else {
        await saver(const UtilitySettings().encode());
      }
      if (!mounted) return;
      form.currentState?.reset();
      setState(() {
        setSettings(const UtilitySettings());
        tab = _UtilityTab.tools;
      });
      message('Saved setup cleared from this device.');
    } on Exception {
      message('Could not clear saved setup on this device.');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> copy(String value) async {
    try {
      await Clipboard.setData(ClipboardData(text: value));
      message('Copied.');
    } on Exception {
      message('Could not copy on this device.');
    }
  }

  Future<void> dial() async {
    final code = ussdCode(settings.ussd);
    if (code == null) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final launched = await const MethodChannel(
          'mobio.utility/dialer',
        ).invokeMethod<bool>('open', {'code': code});
        if (launched == true) return;
      } on PlatformException {
        // The device may not have a compatible dialer.
      } on MissingPluginException {
        // Web, desktop, or native installation without this bridge.
      }
    }
    if (mounted) {
      message('Use Copy, then paste the code into your phone dialer.');
    }
  }

  Future<RideBoard?> connectRideBoard() => Future<RideBoard?>.sync(
    widget.connectBoard,
  ).catchError((Object _) => null);

  void retryRideBoard() {
    // Ignore a second tap before the pending state has been rendered.
    if (boardRetrying) return;
    final pending = connectRideBoard();
    setState(() {
      boardRetrying = true;
      board = pending;
    });
    pending.whenComplete(() {
      if (mounted) boardRetrying = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mobio'),
      actions: [
        IconButton(
          tooltip: 'Privacy and device data',
          onPressed: saving || !restored ? null : manageDeviceData,
          icon: const Icon(Icons.privacy_tip_outlined),
        ),
      ],
    ),
    body: FutureBuilder(
      future: saved,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return switch (tab) {
          _UtilityTab.tools => UtilityToolsScreen(
            settings: settings,
            data: data,
            openSetup: () => setState(() => tab = _UtilityTab.setup),
            copy: copy,
            dial: dial,
            openBioPay: (request) => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (pageContext) {
                  final theme = Theme.of(pageContext);
                  final palette = MobiFamilyPalette.resolve(
                    MobiVisualFamily.payments,
                    theme.brightness,
                  );
                  return Theme(
                    data: palette.apply(theme),
                    child: BioPayScreen(
                      request: request,
                      settings: settings,
                      directory: paymentData,
                      requestOrigin: widget.bioPayRequestOrigin,
                    ),
                  );
                },
              ),
            ),
          ),
          _UtilityTab.rides =>
            settings.country == null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Choose your country in Setup to view local rides.',
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => tab = _UtilityTab.setup),
                        child: const Text('Open setup'),
                      ),
                    ],
                  )
                : FutureBuilder(
                    future: board ??= connectRideBoard(),
                    builder: (context, result) {
                      if (result.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (result.data == null) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'The ride board is unavailable. Your tools still work.',
                                textAlign: TextAlign.center,
                              ),
                              TextButton(
                                onPressed: retryRideBoard,
                                child: const Text('Retry connection'),
                              ),
                            ],
                          ),
                        );
                      }
                      return RideBoardScreen(
                        key: ValueKey(settings.country),
                        settings: settings,
                        board: result.data!,
                      );
                    },
                  ),
          _UtilityTab.setup => setup(),
        };
      },
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tabs.indexOf(tab),
      onDestinationSelected: (value) => setState(() => tab = tabs[value]),
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.build_outlined),
          label: 'Tools',
        ),
        if (widget.rideBoardEnabled)
          const NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            label: 'Rides',
          ),
        const NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          label: 'Setup',
        ),
      ],
    ),
  );

  Widget setup() => Form(
    key: form,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          initialValue: country,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Country'),
          items: countries
              .map(
                (c) => DropdownMenuItem(
                  value: c.key,
                  child: Text(c.value, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (c) => setState(() => country = c),
        ),
        const SizedBox(height: 12),
        field(
          whatsapp,
          'WhatsApp number',
          internationalNumber,
          'Enter a number starting with + and the country code.',
        ),
        const Text(
          'Only shared on a ride post you choose to publish. No verification.',
        ),
        const SizedBox(height: 12),
        field(
          money,
          'Mobile money number or merchant ID',
          mobileMoneyId,
          'Enter a valid number or numeric merchant ID.',
        ),
        const SizedBox(height: 12),
        field(
          ussd,
          'USSD shortcut',
          ussdCode,
          'Enter an operator code such as *123# or #144#.',
          type: TextInputType.visiblePassword,
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Passenger'),
          value: passenger,
          onChanged: (v) => setState(() => passenger = v),
        ),
        SwitchListTile(
          title: const Text('Driver'),
          value: driver,
          onChanged: (v) => setState(() => driver = v),
        ),
        if (driver)
          SegmentedButton<DriverMode>(
            segments: const [
              ButtonSegment(value: DriverMode.oneOff, label: Text('One-off')),
              ButtonSegment(value: DriverMode.regular, label: Text('Regular')),
            ],
            selected: {mode},
            onSelectionChanged: (v) => setState(() => mode = v.single),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: saving ? null : save,
          child: const Text('Save on this device'),
        ),
      ],
    ),
  );

  Widget field(
    TextEditingController controller,
    String label,
    String? Function(String) normalize,
    String error, {
    TextInputType type = TextInputType.phone,
  }) => TextFormField(
    controller: controller,
    keyboardType: type,
    autocorrect: false,
    decoration: InputDecoration(labelText: label),
    validator: (s) =>
        (s ?? '').trim().isEmpty || normalize(s!) != null ? null : error,
  );
}
