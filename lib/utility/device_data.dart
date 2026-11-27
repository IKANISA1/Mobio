import 'package:flutter/material.dart';

/// Explains what the control does; it deliberately does not promise server deletion.
class DeviceDataDialog extends StatelessWidget {
  const DeviceDataDialog({super.key});

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Privacy and device data'),
    content: const SingleChildScrollView(
      child: Text(
        'Your setup and shortcuts are stored on this device. Copying places the '
        'selected value on the system clipboard. Opening your dialer or WhatsApp '
        'hands the selected information to that app.\n\n'
        'BioPay reads only the phone number you pick and does not keep an address '
        'book or payment draft. Sharing a request gives the receiving wallet '
        'number and amount to the app or person you choose.\n\n'
        'If the optional ride board is available, opening it uses an anonymous '
        'session. A ride you publish exposes its route, departure time and '
        'WhatsApp contact to other board users. You can withdraw it from My posts.\n\n'
        'Clearing setup removes saved shortcuts, country and roles from this '
        'device. It does not clear your clipboard or delete ride posts or their '
        'session. Withdraw any posts you no longer want visible before losing '
        'access to this device.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Close'),
      ),
      OutlinedButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Clear saved setup'),
      ),
    ],
  );
}
