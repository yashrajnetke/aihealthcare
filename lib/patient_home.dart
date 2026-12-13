import 'package:flutter/material.dart';

/// A presentation-only homepage. Data and navigation remain owned by Shell.
class PatientHome extends StatelessWidget {
  const PatientHome({super.key, required this.onAction, this.name,
    this.photoUrl, this.city, this.locationBusy = false, this.locationStatus,
    this.unreadCount});
  final ValueChanged<HomeAction> onAction;
  final String? name, photoUrl, city, locationStatus;
  final bool locationBusy;
  /// Null means the inbox has not been verified; never imply zero unread.
  final int? unreadCount;

  static const services = <(HomeAction, IconData, String, String)>[
    (HomeAction.doctors, Icons.medical_services_outlined, 'Find doctors', 'Search clinics'),
    (HomeAction.appointments, Icons.event_available_outlined, 'Book appointment', 'Check service access'),
    (HomeAction.blood, Icons.bloodtype_outlined, 'Prepare a blood request', 'Save and share a private request; not a live dispatch'),
    (HomeAction.donate, Icons.volunteer_activism_outlined, 'Donate blood', 'Manage availability'),
    (HomeAction.ai, Icons.chat_bubble_outline, 'AI health assistant', 'Health education'),
    (HomeAction.prescriptions, Icons.receipt_long_outlined, 'Prescriptions', 'Private records'),
    (HomeAction.reminders, Icons.alarm_outlined, 'Medicine reminders', 'On this device'),
    (HomeAction.facilities, Icons.local_hospital_outlined, 'Blood banks and hospitals', 'Find nearby facilities; confirm stock directly'),
    (HomeAction.family, Icons.groups_outlined, 'Family healthcare', 'Plan care dates'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final type = theme.textTheme;
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10),
      child: Semantics(header: true, child: Text(title,
        style: type.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
    );
    Widget tile(HomeAction action, IconData icon, String title, String subtitle) =>
      Card(
        margin: EdgeInsets.zero, elevation: 0.5,
        color: c.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('home-${action.name}'),
          onTap: () => onAction(action),
          child: Padding(padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              DecoratedBox(decoration: BoxDecoration(color: c.secondaryContainer,
                borderRadius: BorderRadius.circular(12)),
                child: Padding(padding: const EdgeInsets.all(9),
                  child: Icon(icon, color: c.onSecondaryContainer))),
              const SizedBox(height: 10),
              Text(title, style: type.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle, style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
            ])),
        ),
      );
    return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('YOUR HEALTH, YOUR DAY', style: type.labelMedium?.copyWith(
              color: c.primary, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 6),
            Text(name == null || name!.trim().isEmpty ? 'Welcome' : 'Hello, ${name!.trim()}',
              style: type.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          ])),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: unreadCount == null ? 'Appointment updates; unread count unavailable'
              : 'Appointment updates, $unreadCount unread',
            onPressed: () => onAction(HomeAction.notifications),
            icon: unreadCount != null && unreadCount! > 0
              ? Badge(label: Text('$unreadCount'), child: const Icon(Icons.notifications_outlined))
              : const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: 'Your profile', onPressed: () => onAction(HomeAction.profile),
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: c.primaryContainer,
              foregroundColor: c.onPrimaryContainer,
              foregroundImage: photoUrl == null || photoUrl!.isEmpty
                ? null : NetworkImage(photoUrl!),
              onForegroundImageError: photoUrl == null || photoUrl!.isEmpty
                ? null : (_, __) {},
              child: const Icon(Icons.person_outline),
            ),
          ),
        ]),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          key: const ValueKey('home-location'), 
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: locationBusy ? null : () => onAction(HomeAction.location),
          icon: const Icon(Icons.location_on_outlined),
          label: Text(locationBusy ? 'Finding location…' : city ?? 'Choose location'),
        )),
        if (locationStatus != null) Semantics(liveRegion: true, child: Text(locationStatus!)),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const ValueKey('home-search'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56),
            alignment: Alignment.centerLeft, shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16))),
          onPressed: () => onAction(HomeAction.search),
          child: const Row(children: [
            Icon(Icons.search), SizedBox(width: 12),
            Expanded(child: Text('Search doctors, hospitals & services')),
          ]),
        ),
        const SizedBox(height: 16),
        Card(margin: EdgeInsets.zero, elevation: 0, color: c.errorContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Need urgent help?', style: type.titleLarge?.copyWith(
                color: c.onErrorContainer, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('For a life-threatening emergency in India, call 112. Do not wait for an app response.',
                style: TextStyle(color: c.onErrorContainer)),
              const SizedBox(height: 12),
              FilledButton.icon(key: const ValueKey('home-emergency'),
                style: FilledButton.styleFrom(backgroundColor: c.error,
                  foregroundColor: c.onError, minimumSize: const Size(48, 48)),
                onPressed: () => onAction(HomeAction.emergency),
                icon: const Icon(Icons.emergency_outlined),
                label: const Text('Emergency assistance')),
            ]))),
        heading('Quick healthcare services'),
        LayoutBuilder(builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = scale >= 1.5 ? 1 : constraints.maxWidth >= 540 ? 3 : 2;
          const gap = 10.0;
          final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final s in services)
              SizedBox(width: width, child: tile(s.$1, s.$2, s.$3, s.$4)),
          ]);
        }),
        const SizedBox(height: 10),
        Card(margin: EdgeInsets.zero, elevation: 0, child: ListTile(
          leading: const Icon(Icons.folder_open_outlined),
          title: const Text('Medical reports'),
          subtitle: const Text('Report storage is not verified in this build.'),
          trailing: const Icon(Icons.info_outline),
          onTap: () => onAction(HomeAction.reports),
        )),
        heading('Your AI health assistant'),
        Card(margin: EdgeInsets.zero, elevation: 0, color: c.primaryContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Icon(Icons.auto_awesome, color: c.onPrimaryContainer, size: 30),
              const SizedBox(height: 10),
              Text('Understand your health', style: type.titleLarge?.copyWith(
                color: c.onPrimaryContainer, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('Ask general health questions. Not a diagnosis, treatment or emergency service.',
                style: TextStyle(color: c.onPrimaryContainer)),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => onAction(HomeAction.ai),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                child: const Text('Open AI assistant')),
            ]))),
        heading('Your health dashboard'),
        Text('Open your private records to check the latest information. No unverified counts are shown.',
          style: type.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 8),
        for (final entry in const [
          (HomeAction.appointments, Icons.event_outlined, 'Upcoming appointments'),
          (HomeAction.reminders, Icons.alarm_outlined, 'Your medicine reminders'),
          (HomeAction.prescriptions, Icons.receipt_long_outlined, 'Your prescription records'),
          (HomeAction.blood, Icons.bloodtype_outlined, 'Your blood requests'),
        ]) Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(leading: Icon(entry.$2), title: Text(entry.$3),
            trailing: const Icon(Icons.chevron_right), onTap: () => onAction(entry.$1))),
        heading('Every drop matters'),
        const Text('For urgent blood needs, contact your treating hospital directly. Confirm stock with the facility. This app does not reserve blood or provide emergency dispatch.'),
        const SizedBox(height: 16),
      ]),
    ));
  }
}

enum HomeAction { doctors, appointments, blood, donate, ai, prescriptions,
  reminders, facilities, family, reports, emergency, profile, notifications,
  location, search }
