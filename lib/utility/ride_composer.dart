import 'package:flutter/material.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:mobi_app/utility/models.dart';

class RideComposer extends StatefulWidget {
  const RideComposer({super.key, required this.settings, required this.board});
  final UtilitySettings settings;
  final RideBoard board;
  @override
  State<RideComposer> createState() => _ComposeState();
}

class _ComposeState extends State<RideComposer> {
  final from = TextEditingController(), to = TextEditingController();
  bool consent = false, sending = false;
  late bool offer = widget.settings.driver;
  DateTime? departure;
  String? error;
  RidePublishAttempt? attempt;

  @override
  void dispose() {
    from.dispose();
    to.dispose();
    super.dispose();
  }

  Future<void> chooseWhen() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      firstDate: now,
      initialDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (time == null || !mounted) return;
    setState(
      () => departure = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> post() async {
    if (!consent || sending) return;
    final when = departure;
    if (from.text.trim().isEmpty ||
        to.text.trim().isEmpty ||
        when == null ||
        (attempt == null && !when.isAfter(DateTime.now()))) {
      setState(() => error = 'Add the route and a future departure time.');
      return;
    }
    setState(() {
      sending = true;
      attempt ??= RidePublishAttempt();
      error = null;
    });
    try {
      await widget.board.publish(
        attempt: attempt!,
        settings: widget.settings,
        offering: offer,
        from: from.text,
        to: to.text,
        when: when,
      );
      if (mounted) Navigator.pop(context, true);
    } on Exception {
      if (mounted) {
        setState(() {
          sending = false;
          error =
              'Publication not confirmed. Retry this post or check My posts.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !sending,
    child: AlertDialog(
      title: const Text('New ride post'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<bool>(
              initialValue: offer,
              decoration: const InputDecoration(labelText: 'I want to'),
              items: [
                if (widget.settings.driver)
                  const DropdownMenuItem(
                    value: true,
                    child: Text('Offer a ride'),
                  ),
                if (widget.settings.passenger)
                  const DropdownMenuItem(
                    value: false,
                    child: Text('Find a ride'),
                  ),
              ],
              onChanged: attempt != null
                  ? null
                  : (v) {
                      if (v != null) setState(() => offer = v);
                    },
            ),
            TextField(
              controller: from,
              readOnly: attempt != null,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'From (area or town)',
              ),
            ),
            TextField(
              controller: to,
              readOnly: attempt != null,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'To (area or town)'),
            ),
            TextButton(
              onPressed: attempt == null ? chooseWhen : null,
              child: Text(
                departure == null
                    ? 'Choose departure'
                    : '${MaterialLocalizations.of(context).formatShortDate(departure!)} ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(departure!))}',
              ),
            ),
            CheckboxListTile(
              value: consent,
              onChanged: attempt != null
                  ? null
                  : (v) => setState(() => consent = v ?? false),
              title: const Text(
                'Show my unverified WhatsApp number on this ride post until departure or withdrawal.',
              ),
            ),
            if (error != null) Text(error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: sending ? null : () => Navigator.pop(context),
          child: Text(attempt == null ? 'Cancel' : 'Close'),
        ),
        FilledButton(
          onPressed: consent && !sending ? post : null,
          child: Text(
            sending ? 'Posting…' : (attempt == null ? 'Publish' : 'Retry post'),
          ),
        ),
      ],
    ),
  );
}
