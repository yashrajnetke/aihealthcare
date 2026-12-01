import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const doctorSpecialties = [
  'General physician',
  'Cardiologist',
  'Dermatologist',
  'Pediatrician',
  'Orthopedic doctor',
  'Gynecologist',
  'Dentist',
  'Psychiatrist',
];

Uri? doctorSearchUri(String city, String specialty) {
  final area = city.trim();
  if (area.isEmpty || area.length > 100 || !doctorSpecialties.contains(specialty)) {
    return null;
  }
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$specialty in $area',
  });
}

class DoctorFinder extends StatefulWidget {
  const DoctorFinder({super.key});
  @override
  State<DoctorFinder> createState() => _DoctorFinderState();
}

class _DoctorFinderState extends State<DoctorFinder> {
  final city = TextEditingController();
  String specialty = doctorSpecialties.first;
  bool busy = false;
  String? message;
  Uri? failedSearch;

  @override
  void dispose() {
    city.dispose();
    super.dispose();
  }

  Future<void> search() async {
    if (busy) return;
    final uri = doctorSearchUri(city.text, specialty);
    if (uri == null) {
      setState(() => message = 'Enter a city or locality of 1–100 characters.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { busy = true; message = null; failedSearch = null; });
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // A missing browser or Maps handler must not be reported as success.
    } finally {
      if (mounted) setState(() {
        busy = false;
        if (!opened) {
          failedSearch = uri;
          message = 'Could not open Maps. Copy the search link instead.';
        }
      });
    }
  }

  Future<void> copy(Uri uri) async {
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted) setState(() => message = 'Search link copied.');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not copy the search link.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Find doctors')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const Text('Find a doctor or clinic', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('Choose a specialty yourself and search public Maps listings. Verify credentials, availability and fees directly with the clinic. This feature does not recommend a diagnosis, verify providers or book appointments.'),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        initialValue: specialty,
        decoration: const InputDecoration(labelText: 'Specialty'),
        items: [for (final name in doctorSpecialties) DropdownMenuItem(value: name, child: Text(name))],
        onChanged: busy ? null : (value) {
          if (value != null) setState(() { specialty = value; message = null; failedSearch = null; });
        }),
      const SizedBox(height: 16),
      TextField(controller: city, enabled: !busy, maxLength: 100,
        textInputAction: TextInputAction.search, textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => search(),
        onChanged: (_) => setState(() { message = null; failedSearch = null; }),
        decoration: const InputDecoration(labelText: 'City or locality')),
      const Text('Your selected specialty and entered locality are shared with Google when opening Maps. Do not enter a patient name or medical details.'),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: busy ? null : search, icon: const Icon(Icons.map_outlined),
        label: const Text('Search doctors on Maps')),
      if (busy) const LinearProgressIndicator(),
      if (message != null) Semantics(liveRegion: true, child: Text(message!)),
      if (failedSearch != null) TextButton(onPressed: () => copy(failedSearch!),
        child: const Text('Copy search link')),
    ])),
  );
}
