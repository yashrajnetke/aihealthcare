import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'blood_bank_finder.dart';

const indiaEmergencyNumber = '112';
Uri indiaEmergencyDialUri() => Uri(scheme: 'tel', path: indiaEmergencyNumber);

Future<bool> _openDialer(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class EmergencyAssistance extends StatefulWidget {
  const EmergencyAssistance({super.key, this.openDialer = _openDialer});
  final Future<bool> Function(Uri) openDialer;
  @override State<EmergencyAssistance> createState() => _EmergencyAssistanceState();
}

class _EmergencyAssistanceState extends State<EmergencyAssistance> {
  bool busy = false;
  String status = '';

  Future<void> dial() async {
    if (busy) return;
    setState(() { busy = true; status = ''; });
    try {
      final confirmed = await showDialog<bool>(context: context, useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: const Text('Emergency services in India'),
          content: const Text('Open the phone dialer with 112? You must place the call yourself. Only use this number for actual emergencies in India.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open dialer')),
          ],
        ));
      if (!mounted || confirmed != true) return;
      final opened = await widget.openDialer(indiaEmergencyDialUri()).timeout(const Duration(seconds: 10));
      if (mounted) setState(() => status = opened
        ? 'Dialer opened. This app cannot confirm that a call was made.'
        : 'Could not open the dialer. Open your phone app and dial 112 if you are in India.');
    } catch (_) {
      if (mounted) setState(() => status = 'Could not open the dialer. Open your phone app and dial 112 if you are in India.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Emergency assistance')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.emergency_outlined, size: 64, color: Colors.red),
      Text('Get immediate help', style: Theme.of(context).textTheme.headlineSmall),
      const Text('For a serious or life-threatening emergency, contact emergency services immediately. Do not wait for a donor match, AI answer or map result.'),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: busy ? null : dial, icon: const Icon(Icons.phone_outlined),
        label: const Text('Open 112 dialer (India)')),
      const Text('Outside India, use the emergency number for your current country.'),
      if (busy) const Text('Waiting for your confirmation or phone dialer…'),
      if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
      const Divider(),
      OutlinedButton.icon(onPressed: busy ? null : () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BloodBankFinder())),
        icon: const Icon(Icons.local_hospital_outlined), label: const Text('Find hospitals and blood banks')),
      const Text('This app does not dispatch ambulances, reserve blood or send emergency alerts.'),
    ])),
  );
}
