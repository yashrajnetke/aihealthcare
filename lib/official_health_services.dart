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

  Widget service(OfficialHealthService service, IconData icon, String title, String description) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        enabled: !busy,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colors.onSecondaryContainer),
        ),
        title: Text(title, style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        )),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(description),
        ),
        trailing: const Icon(Icons.open_in_new, size: 20),
        onTap: busy ? null : () => open(service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Government healthcare services')),
      body: SafeArea(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Card(
                margin: EdgeInsets.zero,
                color: colors.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.account_balance_outlined, size: 32,
                      color: colors.onPrimaryContainer),
                    const SizedBox(height: 12),
                    Text('Official services in India', style: theme.textTheme.headlineSmall?.copyWith(
                      color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('These links open government websites outside AI Health Care. Internet access is required. No profile details are sent by this app.',
                      style: TextStyle(color: colors.onPrimaryContainer)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              if (busy) const LinearProgressIndicator(semanticsLabel: 'Opening official website'),
              if (status.isNotEmpty) Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(liveRegion: true, child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(padding: const EdgeInsets.all(12), child: Text(status)),
                )),
              ),
              Text('Explore services', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              service(OfficialHealthService.bloodStock, Icons.bloodtype_outlined,
                'Check blood stock on eRaktKosh',
                'Search official stock listings and check the update time. Confirm availability with the blood bank.'),
              service(OfficialHealthService.pmjay, Icons.health_and_safety_outlined,
                'Ayushman Bharat PM-JAY',
                'Find scheme information and official eligibility guidance. AIHC does not determine coverage.'),
              service(OfficialHealthService.abha, Icons.badge_outlined,
                'ABHA and digital health',
                'Learn about health accounts and digital records through the official ABDM website.'),
              const SizedBox(height: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Important information', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text('AIHC does not reserve blood, confirm insurance eligibility, create ABHA accounts, or access government medical records. For emergencies, contact emergency services or your treating hospital directly.'),
                  ]),
                ),
              ),
            ]),
          )),
        ],
      )),
    );
  }
}
