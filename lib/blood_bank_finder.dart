import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

Uri bloodBankMapUri(String city, {bool hospitals = false}) {
  final area = city.trim();
  final category = hospitals ? 'hospitals' : 'blood banks';
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': area.isEmpty ? category : '$category in $area',
  });
}

class BloodBankFinder extends StatefulWidget {
  const BloodBankFinder({super.key});
  @override State<BloodBankFinder> createState() => _BloodBankFinderState();
}

class _BloodBankFinderState extends State<BloodBankFinder> {
  final city = TextEditingController();
  bool busy = false;
  String error = '';
  @override void dispose() { city.dispose(); super.dispose(); }

  Future<void> openMap(bool hospitals) async {
    if (busy) return;
    final area = city.text.trim();
    if (area.isEmpty || area.length > 100) {
      setState(() => error = 'Enter a city or locality first.');
      return;
    }
    setState(() { busy = true; error = ''; });
    try {
      final launched = await launchUrl(bloodBankMapUri(area, hospitals: hospitals),
          mode: LaunchMode.externalApplication);
      if (!launched && mounted) setState(() => error = 'Could not open Google Maps.');
    } catch (_) {
      if (mounted) setState(() => error = 'Could not open Google Maps. Check your browser or Maps app.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Find blood banks and hospitals')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.local_hospital_outlined, size: 64),
      const SizedBox(height: 16),
      const Text('Search for nearby facilities using a city or locality.'),
      const Text('Map listings do not confirm available blood, operating hours or eligibility. Call the facility directly.'),
      const SizedBox(height: 16),
      TextField(controller: city, enabled: !busy, maxLength: 100,
        decoration: const InputDecoration(labelText: 'City or locality', prefixIcon: Icon(Icons.location_city))),
      const Text('When you open Maps, your entered location is shared with Google. No GPS permission is requested by this feature.'),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: busy ? null : () => openMap(false),
        icon: const Icon(Icons.map_outlined), label: const Text('Find blood banks')),
      OutlinedButton.icon(onPressed: busy ? null : () => openMap(true),
        icon: const Icon(Icons.local_hospital), label: const Text('Find hospitals')),
      if (busy) const LinearProgressIndicator(),
      if (error.isNotEmpty) Text(error),
    ]),
  );
}
