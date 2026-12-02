import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

enum OfficialHealthService { bloodStock, pmjay, abha }

Uri officialHealthServiceUri(OfficialHealthService service) => switch (service) {
  OfficialHealthService.bloodStock => Uri.https(
    'www.eraktkosh.mohfw.gov.in', '/BLDAHIMS/bloodbank/stockAvailability.cnt'),
  OfficialHealthService.pmjay => Uri.https('nha.gov.in', '/PM-JAY'),
  OfficialHealthService.abha => Uri.https('abdm.gov.in', '/'),
};

Future<bool> _openOfficialService(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class OfficialHealthServices extends StatefulWidget {
  const OfficialHealthServices({super.key, this.openExternal = _openOfficialService});
  final Future<bool> Function(Uri) openExternal;

  @override
  State<OfficialHealthServices> createState() => _OfficialHealthServicesState();
}

class _OfficialHealthServicesState extends State<OfficialHealthServices> {
  bool busy = false;
  String status = '';

  Future<void> open(OfficialHealthService service) async {
    if (busy) return;
    setState(() { busy = true; status = ''; });
    try {
      final opened = await widget.openExternal(officialHealthServiceUri(service))
          .timeout(const Duration(seconds: 10));
      if (mounted) setState(() => status = opened
          ? 'Official website opened. Follow its instructions and verify results directly.'
          : 'Unable to open the official website. Check your connection and try again.');
    } catch (_) {
      if (mounted) setState(() => status =
          'Unable to open the official website. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget service(OfficialHealthService service, IconData icon, String title, String description) =>
    Card(child: ListTile(
      enabled: !busy,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(description),
      trailing: const Icon(Icons.open_in_new),
      onTap: () => open(service),
    ));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Government healthcare services')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      Text('Official services in India', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 8),
      const Text('These links open government websites outside AI Health Care. Internet access is required. No profile details are sent by this app.'),
      const SizedBox(height: 16),
      service(OfficialHealthService.bloodStock, Icons.bloodtype_outlined,
        'Check blood stock on eRaktKosh',
        'Search official stock listings and check the update time. Confirm availability with the blood bank.'),
      service(OfficialHealthService.pmjay, Icons.health_and_safety_outlined,
        'Ayushman Bharat PM-JAY',
        'Find scheme information and official eligibility guidance. AIHC does not determine coverage.'),
      service(OfficialHealthService.abha, Icons.badge_outlined,
        'ABHA and digital health',
        'Learn about health accounts and digital records through the official ABDM website.'),
      const SizedBox(height: 12),
      if (busy) const LinearProgressIndicator(semanticsLabel: 'Opening official website'),
      if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
      const SizedBox(height: 16),
      const Text('AIHC does not reserve blood, confirm insurance eligibility, create ABHA accounts, or access government medical records. For emergencies, contact emergency services or your treating hospital directly.'),
    ])),
  );
}
