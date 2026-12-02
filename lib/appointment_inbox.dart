import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AppointmentNotice {
  const AppointmentNotice(this.id, this.state, this.role, this.read, this.createdMs);
  final String id, state, role;
  final bool read;
  final int createdMs;
  static AppointmentNotice? parse(dynamic data) {
    if (data is! Map || data['id'] is! String || data['read'] is! bool ||
        data['createdMs'] is! int || !const ['requested','confirmed','declined','canceled','providerCanceled'].contains(data['state']) ||
        !const ['patient','provider'].contains(data['role'])) return null;
    final ms = data['createdMs'] as int;
    final id = data['id'] as String;
    final state = data['state'] as String;
    final pattern = RegExp(r'^[A-Za-z0-9_-]{1,128}
    return AppointmentNotice(data['id'] as String, data['state'] as String,
      data['role'] as String, data['read'] as bool, ms);
  }
  String get title => switch (state) {
    'requested' => role == 'provider' ? 'New appointment request' : 'Appointment request recorded',
    'confirmed' => 'Appointment confirmed',
    'declined' => 'Appointment declined',
    'providerCanceled' => 'Appointment canceled by provider',
    _ => 'Appointment canceled',
  };
}

class AppointmentInbox extends StatefulWidget {
  const AppointmentInbox({super.key});
  @override
  State<AppointmentInbox> createState() => _AppointmentInboxState();
}
class _AppointmentInboxState extends State<AppointmentInbox> {
  final service = FirebaseFunctions.instanceFor(region: 'us-central1');
  final owner = FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => owner != null && FirebaseAuth.instance.currentUser?.uid == owner;
  List<AppointmentNotice> notices = [];
  bool busy = false;
  String error = '';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    if (busy || !authorized) return;
    setState(() { busy = true; error = ''; notices = []; });
    try {
      final result = await service.httpsCallable('listAppointmentInboxV1',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 30))).call();
      final data = result.data;
      if (data is! Map || data['events'] is! List) throw StateError('Invalid response');
      final values = (data['events'] as List).map(AppointmentNotice.parse).whereType<AppointmentNotice>().toList();
      if (mounted && authorized) setState(() => notices = values);
    } catch (_) {
      if (mounted && authorized) setState(() => error = 'Unable to load updates. Verify your email and connection, or try again later.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> mark(AppointmentNotice notice) async {
    if (busy || notice.read || !authorized) return;
    setState(() { busy = true; error = ''; });
    try {
      final result = await service.httpsCallable('markAppointmentNoticeReadV1',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 30))).call({'id': notice.id});
      if (result.data is! Map || result.data['read'] != true) throw StateError('Not acknowledged');
      if (mounted && authorized) setState(() => notices = notices.map((n) => n.id == notice.id
        ? AppointmentNotice(n.id,n.state,n.role,true,n.createdMs) : n).toList());
    } catch (_) {
      if (mounted && authorized) setState(() => error = 'Could not mark this update as read. Try again.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Appointment updates'), actions: [
      IconButton(tooltip:'Refresh updates', onPressed: busy || !authorized ? null : load, icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Private appointment status updates. Refresh to check for changes. This is not a push or emergency alert service.'),
      if (busy) const Padding(padding: EdgeInsets.all(12), child: Text('Loading or saving updates…')),
      if (error.isNotEmpty) Text(error),
      if (authorized && !busy && error.isEmpty && notices.isEmpty) const Padding(
        padding: EdgeInsets.all(20), child: Text('No appointment updates yet.')),
      if (!authorized) const Text('Sign in again to view your private updates.'),
      for (final notice in authorized ? notices : const <AppointmentNotice>[])
        Card(child: ListTile(
          leading: Icon(notice.read ? Icons.mark_email_read_outlined : Icons.notifications_outlined),
          title: Text(notice.title),
          subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(
            DateTime.fromMillisecondsSinceEpoch(notice.createdMs))),
          trailing: notice.read ? const Text('Read') : TextButton(
            onPressed: busy ? null : () => mark(notice), child: const Text('Mark read')),
        )),
      const Text('Showing up to 50 recent updates. Open Appointments for the current booking status.'),
    ])),
  );
}
);
    final suffix = '_$state';
    if (!id.endsWith(suffix) || !pattern.hasMatch(id.substring(0, id.length - suffix.length))) return null;
    if (ms <= 0 || ms > 253402300799999) return null;
    return AppointmentNotice(data['id'] as String, data['state'] as String,
      data['role'] as String, data['read'] as bool, ms);
  }
  String get title => switch (state) {
    'requested' => role == 'provider' ? 'New appointment request' : 'Appointment request recorded',
    'confirmed' => 'Appointment confirmed',
    'declined' => 'Appointment declined',
    'providerCanceled' => 'Appointment canceled by provider',
    _ => 'Appointment canceled',
  };
}

class AppointmentInbox extends StatefulWidget {
  const AppointmentInbox({super.key});
  @override
  State<AppointmentInbox> createState() => _AppointmentInboxState();
}
class _AppointmentInboxState extends State<AppointmentInbox> {
  final service = FirebaseFunctions.instanceFor(region: 'us-central1');
  List<AppointmentNotice> notices = [];
  bool busy = false;
  String error = '';
  @override
  void initState() { super.initState(); load(); }
  Future<void> load() async {
    if (busy) return;
    setState(() { busy = true; error = ''; });
    try {
      final result = await service.httpsCallable('listAppointmentInboxV1',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 30))).call();
      final data = result.data;
      if (data is! Map || data['events'] is! List) throw StateError('Invalid response');
      final values = (data['events'] as List).map(AppointmentNotice.parse).whereType<AppointmentNotice>().toList();
      if (mounted) setState(() => notices = values);
    } catch (_) {
      if (mounted) setState(() => error = 'Unable to load updates. Verify your email and connection, or try again later.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> mark(AppointmentNotice notice) async {
    if (busy || notice.read) return;
    setState(() { busy = true; error = ''; });
    try {
      final result = await service.httpsCallable('markAppointmentNoticeReadV1',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 30))).call({'id': notice.id});
      if (result.data is! Map || result.data['read'] != true) throw StateError('Not acknowledged');
      if (mounted) setState(() => notices = notices.map((n) => n.id == notice.id
        ? AppointmentNotice(n.id,n.state,n.role,true,n.createdMs) : n).toList());
    } catch (_) {
      if (mounted) setState(() => error = 'Could not mark this update as read. Try again.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Appointment updates'), actions: [
      IconButton(tooltip:'Refresh updates', onPressed: busy ? null : load, icon: const Icon(Icons.refresh)),
    ]),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Private appointment status updates. Refresh to check for changes. This is not a push or emergency alert service.'),
      if (busy) const Padding(padding: EdgeInsets.all(12), child: Text('Loading or saving updates…')),
      if (error.isNotEmpty) Text(error),
      if (!busy && error.isEmpty && notices.isEmpty) const Padding(
        padding: EdgeInsets.all(20), child: Text('No appointment updates yet.')),
      for (final notice in notices)
        Card(child: ListTile(
          leading: Icon(notice.read ? Icons.mark_email_read_outlined : Icons.notifications_outlined),
          title: Text(notice.title),
          subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(
            DateTime.fromMillisecondsSinceEpoch(notice.createdMs))),
          trailing: notice.read ? const Text('Read') : TextButton(
            onPressed: busy ? null : () => mark(notice), child: const Text('Mark read')),
        )),
      const Text('Showing up to 50 recent updates. Open Appointments for the current booking status.'),
    ])),
  );
}
