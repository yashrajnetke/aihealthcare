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
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    final greeting = name == null || name!.trim().isEmpty
        ? 'Welcome' : 'Hello, ${name!.trim()}';

    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Semantics(header: true, child: Text(title,
        style: type.titleLarge?.copyWith(fontWeight: FontWeight.w700,
          letterSpacing: -0.4))),
    );

    Widget iconTile(IconData icon, Color background, Color foreground,
        {double size = 38}) => Container(
      width: size, height: size,
      decoration: BoxDecoration(color: background,
        borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: Icon(icon, color: foreground, size: 21),
    );

    Widget panel({required Widget child, Color? background, Color? border,
        double radius = 20, VoidCallback? onTap, Key? actionKey}) {
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: border ?? c.outlineVariant),
      );
      return Material(
        color: background ?? c.surfaceContainerLow,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? child : InkWell(
          key: actionKey, onTap: onTap, child: child),
      );
    }

    Widget tile((HomeAction, IconData, String, String) service,
        {bool featured = false}) {
      final action = service.$1;
      final foreground = featured ? c.onPrimaryContainer : c.onSurface;
      return panel(
        background: featured ? c.primaryContainer : c.surfaceContainerLow,
        border: featured ? Colors.transparent : c.outlineVariant,
        actionKey: ValueKey('home-${action.name}'),
        onTap: () => onAction(action),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              iconTile(service.$2,
                featured ? c.surface : c.secondaryContainer,
                featured ? c.primary : c.onSecondaryContainer),
              const Spacer(),
              Icon(Icons.north_east, color: foreground, size: 16),
            ]),
            const SizedBox(height: 10),
            Text(service.$3, style: type.titleSmall?.copyWith(
              color: foreground, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(service.$4, style: type.bodySmall?.copyWith(
              color: featured ? foreground : c.onSurfaceVariant)),
          ]),
        ),
      );
    }

    Widget serviceGrid(List<(HomeAction, IconData, String, String)> items,
        {bool featured = false}) => LayoutBuilder(
      builder: (context, constraints) {
        final columns = largeText ? 1
          : constraints.maxWidth >= 600 && !featured ? 3 : 2;
        const gap = 10.0;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final item in items)
            SizedBox(width: width, child: tile(item, featured: featured)),
        ]);
      },
    );

    Widget compactRecord(HomeAction action, IconData icon, String label,
        {String? subtitle}) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: iconTile(icon, c.secondaryContainer, c.onSecondaryContainer),
      title: Text(label, style: type.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle,
        style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
      trailing: Icon(Icons.chevron_right, color: c.onSurfaceVariant),
      onTap: () => onAction(action),
    );

    final blood = services.firstWhere((s) => s.$1 == HomeAction.blood);
    final priority = services.where((s) =>
      s.$1 == HomeAction.doctors || s.$1 == HomeAction.appointments).toList();
    final otherServices = services.where((s) =>
      s.$1 != HomeAction.doctors && s.$1 != HomeAction.appointments &&
      s.$1 != HomeAction.blood && s.$1 != HomeAction.ai).toList();

    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('YOUR HEALTH, YOUR DAY', style: type.labelSmall?.copyWith(
              color: c.primary, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
            const SizedBox(height: 4),
            Text(greeting, style: type.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800, letterSpacing: -0.6)),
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
              radius: 19,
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
          style: TextButton.styleFrom(minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: locationBusy ? null : () => onAction(HomeAction.location),
          icon: const Icon(Icons.location_on_outlined, size: 19),
          label: Text(locationBusy ? 'Finding location…' : city ?? 'Choose location'),
        )),
        if (locationStatus != null)
          Semantics(liveRegion: true, child: Text(locationStatus!)),
        OutlinedButton(
          key: const ValueKey('home-search'),
          style: OutlinedButton.styleFrom(
            backgroundColor: c.surfaceContainerLow,
            side: BorderSide(color: c.outlineVariant),
            minimumSize: const Size(48, 52), alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: () => onAction(HomeAction.search),
          child: Row(children: [
            Icon(Icons.search, color: c.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(child: Text('Search doctors, hospitals & services',
              style: type.bodyMedium?.copyWith(color: c.onSurfaceVariant))),
          ]),
        ),
        const SizedBox(height: 12),

        // Keep the emergency entry on the first viewport at ordinary text sizes.
        panel(background: c.errorContainer, border: Colors.transparent,
          radius: 16, child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.emergency_outlined, color: c.onErrorContainer, size: 22),
                const SizedBox(width: 8),
                Expanded(child: Text('Need urgent help?',
                  style: type.titleMedium?.copyWith(color: c.onErrorContainer,
                    fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 4),
              Text('For a life-threatening emergency in India, call 112. Do not wait for an app response.',
                style: type.bodySmall?.copyWith(color: c.onErrorContainer)),
              const SizedBox(height: 8),
              FilledButton.icon(key: const ValueKey('home-emergency'),
                style: FilledButton.styleFrom(backgroundColor: c.error,
                  foregroundColor: c.onError, minimumSize: const Size(48, 48)),
                onPressed: () => onAction(HomeAction.emergency),
                icon: const Icon(Icons.emergency_outlined, size: 18),
                label: const Text('Emergency assistance')),
            ]),
          )),
        const SizedBox(height: 16),

        // Editorial feature card, rather than another repetitive service tile.
        panel(background: c.primaryContainer, border: Colors.transparent,
          radius: 24, child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('YOUR AI HEALTH ASSISTANT',
                  style: type.labelSmall?.copyWith(color: c.onPrimaryContainer,
                    letterSpacing: 0.8, fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                iconTile(Icons.auto_awesome, c.surface, c.primary, size: 42),
              ]),
              const SizedBox(height: 8),
              Text('Understand your health', style: type.headlineSmall?.copyWith(
                color: c.onPrimaryContainer, fontWeight: FontWeight.w800,
                letterSpacing: -0.5)),
              const SizedBox(height: 6),
              Text('Ask general health questions. Not a diagnosis, treatment or emergency service.',
                style: type.bodySmall?.copyWith(color: c.onPrimaryContainer)),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('home-ai'),
                onPressed: () => onAction(HomeAction.ai),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Open AI assistant')),
            ]),
          )),

        heading('Quick healthcare services'),
        serviceGrid(priority, featured: true),
        const SizedBox(height: 10),
        panel(actionKey: const ValueKey('home-blood'),
          onTap: () => onAction(HomeAction.blood),
          child: Padding(padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              iconTile(blood.$2, c.errorContainer, c.onErrorContainer, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(blood.$3, style: type.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(blood.$4, style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
              ])),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: c.onSurfaceVariant),
            ]),
          )),
        const SizedBox(height: 10),
        serviceGrid(otherServices),

        heading('Your health dashboard'),
        Text('Open your private records to check the latest information. No unverified counts are shown.',
          style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 12),
        panel(child: Column(children: [
          compactRecord(HomeAction.appointments, Icons.event_outlined, 'Upcoming appointments'),
          Divider(height: 1, indent: 62, endIndent: 12, color: c.outlineVariant),
          compactRecord(HomeAction.reminders, Icons.alarm_outlined, 'Your medicine reminders'),
          Divider(height: 1, indent: 62, endIndent: 12, color: c.outlineVariant),
          compactRecord(HomeAction.prescriptions, Icons.receipt_long_outlined, 'Your prescription records'),
          Divider(height: 1, indent: 62, endIndent: 12, color: c.outlineVariant),
          compactRecord(HomeAction.blood, Icons.bloodtype_outlined, 'Your blood requests'),
          Divider(height: 1, indent: 62, endIndent: 12, color: c.outlineVariant),
          compactRecord(HomeAction.reports, Icons.folder_open_outlined, 'Medical reports',
            subtitle: 'Report storage is not verified in this build.'),
        ])),
        heading('Every drop matters'),
        panel(child: Padding(padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.favorite_border, color: c.primary),
            const SizedBox(width: 10),
            Expanded(child: Text('For urgent blood needs, contact your treating hospital directly. Confirm stock with the facility. This app does not reserve blood or provide emergency dispatch.',
              style: type.bodySmall?.copyWith(color: c.onSurfaceVariant))),
          ]),
        )),
        const SizedBox(height: 16),
      ]),
    ));
  }
}

enum HomeAction { doctors, appointments, blood, donate, ai, prescriptions,
  reminders, facilities, family, reports, emergency, profile, notifications,
  location, search }
