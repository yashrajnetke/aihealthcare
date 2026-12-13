import 'dart:async';
import 'package:flutter/material.dart';
import 'location_service.dart';
import 'location_field.dart';
import 'auth_theme.dart';
import 'dashboard_motion_icon.dart';
import 'package:flutter/services.dart';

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

Uri? doctorSearchUri(String city, String specialty, {String? country}) {
  final forbidden = RegExp(r'[\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]');
  if (forbidden.hasMatch(city) || forbidden.hasMatch(country ?? '')) return null;
  final area = city.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (area.isEmpty || city.trim().length > 100 || !doctorSpecialties.contains(specialty)) {
    return null;
  }
  final region = country?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (region.length > 100) return null;
  final lower = area.toLowerCase();
  final countryLower = region.toLowerCase();
  final location = region.isEmpty || lower == countryLower ||
      lower.endsWith(', $countryLower') ? area : '$area, $region';
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$specialty in $location',
  });
}

class DoctorFinder extends StatefulWidget {
  const DoctorFinder({super.key, this.openMaps});
  final Future<bool> Function(Uri)? openMaps;
  @override
  State<DoctorFinder> createState() => _DoctorFinderState();
}

class _DoctorFinderState extends State<DoctorFinder> {
  final city = TextEditingController();
  final locationKey = GlobalKey<LocationFieldState>();
  String specialty = doctorSpecialties.first;
  bool busy = false;
  String? message;
  Uri? failedSearch;
  Future<bool>? _launchPending;

  @override
  void dispose() {
    city.dispose();
    super.dispose();
  }

  Future<void> search() async {
    if (busy) return;
    if (_launchPending != null) {
      setState(() => message = failedSearch == null
        ? 'The previous Maps request is still pending. Please retry when it finishes.'
        : 'The previous Maps request is still pending. You can copy the link instead.');
      return;
    }
    if (locationKey.currentState?.locating == true || locationKey.currentState?.choosingCountry == true) {
      setState(() => message = 'Finish the location lookup before searching.');
      return;
    }
    final uri = doctorSearchUri(city.text, specialty,
      country: locationKey.currentState?.countryName);
    if (uri == null) {
      setState(() { failedSearch = null; message = 'Enter a city or locality of 1–100 characters.'; });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { busy = true; message = null; failedSearch = null; });
    var opened = false, timedOut = false, active = true;
    late final Future<bool> pending;
    pending = Future<bool>.sync(() => widget.openMaps?.call(uri) ??
      launchDoctorMaps(uri, current: () => active && mounted &&
        ModalRoute.of(context)?.isCurrent != false)).whenComplete(() {
      if (identical(_launchPending, pending)) _launchPending = null;
    });
    _launchPending = pending;
    try {
      opened = await pending.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      timedOut = true;
    } catch (_) {
      // No success claim when the operating system rejects a launch.
    } finally {
      active = false;
      if (mounted) setState(() {
        busy = false;
        if (!opened) {
          failedSearch = uri;
          message = timedOut
            ? 'Maps did not respond. Copy the search link or retry when the previous request finishes.'
            : 'Could not open Maps. Copy the search link instead.';
        }
      });
    }
  }

  Future<void> copy(Uri uri) async {
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (mounted && failedSearch == uri) setState(() => message = 'Search link copied.');
    } catch (_) {
      if (mounted && failedSearch == uri) setState(() => message = 'Could not copy the search link.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = authTheme(Theme.of(context));
    final c = theme.colorScheme;
    final t = theme.textTheme;
    Widget heading(String label) => Text(label, style: t.titleSmall?.copyWith(
      fontSize: 17, fontWeight: FontWeight.w600));
    return Theme(data: theme, child: Scaffold(
      backgroundColor: c.surfaceContainerLowest,
      appBar: AppBar(
        backgroundColor: c.surfaceContainerLowest,
        foregroundColor: c.onSurface,
        title: Text('Find doctors', style: t.titleMedium?.copyWith(fontSize: 20)),
      ),
      body: SafeArea(child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DecoratedBox(
              decoration: BoxDecoration(color: c.primaryContainer,
                borderRadius: BorderRadius.circular(20)),
              child: Padding(padding: const EdgeInsets.all(16),
                child: LayoutBuilder(builder: (context, limits) {
                  final showArt = limits.maxWidth >= 240 &&
                    MediaQuery.textScalerOf(context).scale(14) <= 18;
                  return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('HEALTHCARE DIRECTORY', style: t.labelSmall?.copyWith(
                        color: c.primary, letterSpacing: .7)),
                      const SizedBox(height: 6),
                      Text('Find a doctor near you', style: t.headlineSmall?.copyWith(
                        color: c.onPrimaryContainer)),
                      const SizedBox(height: 6),
                      Text('Explore doctors and clinics in your preferred location.',
                        style: t.bodyMedium?.copyWith(color: c.onPrimaryContainer)),
                    ])),
                    if (showArt) ...[
                      const SizedBox(width: 12),
                      ExcludeSemantics(child: Container(width: 68, height: 68,
                        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                        child: Center(child: DashboardMotionIcon(Icons.medical_services_outlined,
                          size: 34, color: c.primary)))),
                    ],
                  ]);
                })),
            ),
            const SizedBox(height: 24),
            heading('Choose specialty'),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: specialty,
              isExpanded: true,
              itemHeight: null,
              style: t.bodyMedium?.copyWith(fontSize: 16, color: c.onSurface),
              decoration: const InputDecoration(labelText: 'Medical specialty',
                prefixIcon: DashboardMotionIcon(Icons.medical_services_outlined)),
              items: [for (final name in doctorSpecialties)
                DropdownMenuItem(value: name, child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(name)))],
              onChanged: busy ? null : (value) {
                if (value != null) setState(() {
                  specialty = value; message = null; failedSearch = null;
                });
              }),
            const SizedBox(height: 24),
            heading('Preferred location'),
            const SizedBox(height: 10),
            LocationField(key: locationKey, controller: city, enabled: !busy,
              maxLength: 100, label: 'City or locality', allowCountry: true,
              premium: true, showLocationNotice: false,
              onSubmitted: (_) => search(),
              onChanged: (_) => setState(() { message = null; failedSearch = null; })),
            const SizedBox(height: 14),
            // Essential privacy disclosure is visible BEFORE the external action.
            Text('Your selected specialty and entered locality, including country, are shared with Google when opening Maps. Do not enter a patient name or medical details.',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
            const SizedBox(height: 14),
            FilledButton(onPressed: busy ? null : search,
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                DashboardMotionIcon(Icons.map_outlined, size: 21),
                SizedBox(width: 10),
                Flexible(child: Text('Search doctors on Maps', textAlign: TextAlign.center)),
              ])),
            if (busy) ...[
              const SizedBox(height: 10),
              const LinearProgressIndicator(semanticsLabel: 'Opening Maps'),
            ],
            if (message != null) ...[
              const SizedBox(height: 10),
              Semantics(liveRegion: true, child: Text(message!,
                style: t.bodyMedium?.copyWith(color: c.onSurface))),
            ],
            if (failedSearch != null) TextButton(onPressed: busy ? null : () => copy(failedSearch!),
              child: const Text('Copy search link')),
            const SizedBox(height: 16),
            DecoratedBox(decoration: BoxDecoration(color: c.secondaryContainer,
              borderRadius: BorderRadius.circular(16)),
              child: Padding(padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.info_outline, color: c.onSecondaryContainer),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Before you search', style: t.titleSmall?.copyWith(
                      color: c.onSecondaryContainer))),
                  ]),
                  const SizedBox(height: 8),
                  Text('Choose a specialty yourself and search public Maps listings. Verify credentials, availability and fees directly with the clinic. This feature does not recommend a diagnosis, verify providers or book appointments.',
                    style: t.bodySmall?.copyWith(color: c.onSecondaryContainer)),
                  const SizedBox(height: 8),
                  Text('Location is optional; device geocoding may use an online service. Only the selected city is filled.',
                    style: t.bodySmall?.copyWith(color: c.onSecondaryContainer)),
                ]))),
          ]),
        )),
      )),
    ));
  }
}
