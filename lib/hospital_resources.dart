import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:flutter/services.dart';

typedef ResourceCall = Future<Map<String, dynamic>> Function(String, Map<String, dynamic>);
const resourceKeys = ['generalBeds', 'icuBeds', 'ventilators'];
const resourceLabels = ['General beds', 'ICU beds', 'Ventilators'];
const resourceMaxAgeMs = 30 * 60 * 1000;

bool resourceId(Object? id) => id is String && RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id);
bool resourceText(Object? value, int max) => value is String && value.trim().isNotEmpty && value.length <= max;
int? resourceCount(String value) {
  final n = int.tryParse(value.trim());
  return n != null && n >= 0 && n <= 10000 ? n : null;
}

class HospitalReport {
  const HospitalReport(this.name, this.city, this.counts, this.reported, this.remainingMs);
  final String name, city;
  final List<int> counts;
  final int reported, remainingMs;

  static HospitalReport parse(Object? raw, int checked, int elapsed) {
    if (raw is! Map || !resourceId(raw['facilityId']) ||
        !resourceText(raw['name'], 150) || !resourceText(raw['city'], 100)) {
      throw const FormatException('Invalid facility');
    }
    final reported = raw['reportedAtMs'];
    final expiry = raw['expiresAtMs'];
    if (reported is! int || expiry is! int || reported <= 0 || reported > checked ||
        checked > 8640000000000000 || expiry != reported + resourceMaxAgeMs ||
        expiry <= checked) {
      throw const FormatException('Invalid report timestamp');
    }
    final counts = resourceKeys.map((key) {
      final n = raw[key];
      if (n is! int || n < 0 || n > 10000) throw const FormatException('Invalid count');
      return n;
    }).toList(growable: false);
    return HospitalReport(raw['name'] as String, raw['city'] as String,
      counts, reported, expiry - checked - elapsed);
  }
}

class HospitalResources extends StatefulWidget {
  const HospitalResources({super.key, this.providerView = false, this.callOverride});
  final bool providerView;
  final ResourceCall? callOverride;

  @override State<HospitalResources> createState() => _HospitalResourcesState();
}

class _HospitalResourcesState extends State<HospitalResources> with WidgetsBindingObserver {
  final city = TextEditingController();
  final countFields = List.generate(3, (_) => TextEditingController());
  late final String? owner = widget.callOverride == null ? FirebaseAuth.instance.currentUser?.uid : 'test';
  bool get authorized => widget.callOverride != null || (owner != null && FirebaseAuth.instance.currentUser?.uid == owner);
  final freshness = Stopwatch();
  Timer? ticker;
  List<HospitalReport> reports = [];
  String? facilityId, facilityName;
  bool busy = false, attest = false;
  String status = '';
  int generation = 0;

  @override void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && reports.isNotEmpty && reports.any((r) => r.remainingMs <= freshness.elapsedMilliseconds)) {
        setState(() {
          reports.removeWhere((r) => r.remainingMs <= freshness.elapsedMilliseconds);
          if (reports.isEmpty) status = 'Reports expired. Refresh to check availability.';
        });
      }
    });
  }

  @override void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {
        generation++;
        reports = [];
        if (!widget.providerView) status = 'Refresh to check current availability.';
      });
    }
  }

  @override void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    city.dispose();
    for (final field in countFields) { field.dispose(); }
    super.dispose();
  }

  Future<Map<String, dynamic>> call(String name, Map<String, dynamic> args) async {
    if (!authorized) throw StateError('Session changed');
    final override = widget.callOverride;
    if (override != null) return override(name, args);
    final result = await FirebaseFunctions.instanceFor(region: 'us-central1')
      .httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 35))).call<dynamic>(args);
    if (!authorized || result.data is! Map) throw StateError('Invalid response');
    return Map<String, dynamic>.from(result.data as Map);
  }

  String errorText(Object e) {
    if (e is FirebaseFunctionsException) {
      if (e.code == 'permission-denied' || e.code == 'unauthenticated') {
        return widget.providerView ? 'This account is not authorized hospital staff.' : 'Sign in and verify your email.';
      }
      if (e.code == 'resource-exhausted') return 'Too many requests. Try again later.';
    }
    return 'Hospital availability service unavailable. Contact the hospital directly.';
  }

  Future<void> search() async {
    final area = city.text.trim();
    if (busy || !authorized) return;
    if (!resourceText(area, 100)) {
      setState(() => status = 'Enter a city.');
      return;
    }
    final current = ++generation;
    setState(() { busy = true; status = ''; reports = []; });
    FocusScope.of(context).unfocus();
    final latency = Stopwatch()..start();
    try {
      final data = await call('listHospitalResourcesV1', {'city': area});
      final checked = data['checkedAtMs'];
      final raw = data['reports'];
      if (checked is! int || checked <= 0 || raw is! List || raw.length > 50 ||
          data['truncated'] is! bool) throw const FormatException('Invalid response');
      final parsed = raw.map((v) => HospitalReport.parse(v, checked, latency.elapsedMilliseconds))
        .where((r) => r.remainingMs > 0).toList();
      if (mounted && authorized && current == generation) {
        freshness..reset()..start();
        setState(() {
          reports = parsed;
          status = parsed.isEmpty ? 'No fresh reports returned. Availability is unknown.'
            : data['truncated'] == true ? 'Partial results only; contact hospitals directly.' : 'Hospital-reported results; confirm directly.';
        });
      }
    } catch (e) {
      if (mounted && current == generation) setState(() => status = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> loadAssignment() async {
    if (busy || !authorized) return;
    setState(() { busy = true; status = ''; facilityId = null; facilityName = null; attest = false; });
    try {
      final data = await call('getHospitalResourceAssignmentV1', {});
      if (!resourceId(data['facilityId']) || !resourceText(data['name'], 150)) {
        throw const FormatException('Invalid assignment');
      }
      if (mounted && authorized) setState(() {
        facilityId = data['facilityId'] as String;
        facilityName = data['name'] as String;
      });
    } catch (e) {
      if (mounted) setState(() => status = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> publish() async {
    final id = facilityId;
    final counts = countFields.map((c) => resourceCount(c.text)).toList();
    if (busy || !authorized || !attest || id == null) return;
    if (counts.any((n) => n == null)) {
      setState(() => status = 'Enter a whole number from 0 to 10000 in each field.');
      return;
    }
    setState(() { busy = true; status = ''; attest = false; });
    FocusScope.of(context).unfocus();
    try {
      final data = await call('publishHospitalResourcesV1', {
        'facilityId': id,
        'counts': {for (int i = 0; i < resourceKeys.length; i++) resourceKeys[i]: counts[i]},
        'attest': true,
      });
      final raw = data['report'];
      if (raw is! Map || raw['facilityId'] != id || raw['reportedAtMs'] is! int) {
        throw const FormatException('Unconfirmed report');
      }
      final parsed = HospitalReport.parse(raw, raw['reportedAtMs'] as int, 0);
      if (mounted && authorized) setState(() {
        status = 'Server accepted report for ${parsed.name}. Expires after 30 minutes.';
        for (final field in countFields) { field.clear(); }
      });
    } catch (e) {
      if (mounted) setState(() => status = errorText(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.providerView ? 'Report hospital resources' : 'Hospital availability')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      const CareBanner(eyebrow:'HOSPITAL CARE',title:'Hospital resources',description:'Review or report hospital resource availability.',icon:Icons.local_hospital_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Confirm directly',message:'Hospital-reported counts are not reservations or guarantees. For emergencies, call 112 in India or contact the treating hospital immediately.',urgent:true),
        const SizedBox(height:14),
      const SizedBox(height: 16),
      if (!widget.providerView) ...[
        TextField(controller: city, enabled: !busy, maxLength: 100,
          decoration: const InputDecoration(labelText: 'City'),
          onChanged: (_) => setState(() { generation++; reports = []; status = ''; })),
        const SizedBox(height:10),
        FilledButton.icon(onPressed: busy ? null : search, icon: const DashboardMotionIcon(Icons.search), label: const Text('Check availability')),
      ] else ...[
        OutlinedButton(onPressed: busy ? null : loadAssignment, child: const Text('Load my authorized hospital')),
        if (facilityName != null) ...[
          Text(facilityName!, style: Theme.of(context).textTheme.titleLarge),
          for (int i = 0; i < resourceKeys.length; i++) Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextField(controller: countFields[i], enabled: !busy,
              keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
              decoration: InputDecoration(labelText: resourceLabels[i]),
              onChanged: (_) => setState(() => attest = false)),
          ),
          CheckboxListTile(contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,value: attest, onChanged: busy ? null : (v) => setState(() => attest = v == true),
            title: const Text('I confirm these counts are current and authorized for publication.')),
          FilledButton(onPressed: busy || !attest ? null : publish, child: const Text('Publish availability')),
        ],
      ],
      if (busy) const LinearProgressIndicator(),
      if (status.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(liveRegion: true, child: Text(status))),
      for (final r in reports)
        if (r.remainingMs > freshness.elapsedMilliseconds) Card(child: Padding(
          padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: Theme.of(context).textTheme.titleMedium),
            Text(r.city),
            for (int i = 0; i < resourceLabels.length; i++) Text('${resourceLabels[i]}: ${r.counts[i]}'),
            Text('Reported: ${DateTime.fromMillisecondsSinceEpoch(r.reported).toLocal()}'),
            const Text('Confirm directly with the hospital.'),
          ]))),
    ])),
  );
}
