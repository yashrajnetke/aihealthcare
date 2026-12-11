import 'package:flutter/material.dart';
import 'staging_firebase.dart';

// Production remains Spark until an authorized backend is actually deployed.
// Staging may opt in to validate callable flows without changing production.
const serverWorkflowsEnabled = bool.fromEnvironment(
  'AIHC_SERVER_WORKFLOWS', defaultValue: aihcStaging,
);

class ServiceAvailabilityNotice extends StatelessWidget {
  const ServiceAvailabilityNotice({super.key});
  @override
  Widget build(BuildContext context) => const Card(child: Padding(
    padding: EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Current service availability', style: TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(height: 6),
        Text('This build uses the free Firebase setup. Personal records, profile and device tools have separate connections. Live matching, booking, online AI and push alerts require an enabled server.'),
        SizedBox(height: 6),
        Text('Private records do not send requests to hospitals. If account storage is unavailable, the record screen will report an error.'),
      ],
    ),
  ));
}

class ServiceUnavailableScreen extends StatelessWidget {
  const ServiceUnavailableScreen({super.key, required this.feature, this.alternativeLabel, this.onAlternative});
  final String feature;
  final String? alternativeLabel;
  final VoidCallback? onAlternative;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(feature)),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.cloud_off, size: 56),
      const SizedBox(height: 16),
      Text('$feature is not enabled in this build.', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const Text('No request has been sent. This service needs a configured and deployed backend.'),
      const SizedBox(height: 8),
      const Text('For urgent care, contact your hospital directly or call 112 in India. Do not wait for this app.'),
      const SizedBox(height: 24),
      if (onAlternative != null && alternativeLabel != null)
        FilledButton(onPressed: onAlternative, child: Text(alternativeLabel!)),
      OutlinedButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Go back')),
    ])),
  );
}
