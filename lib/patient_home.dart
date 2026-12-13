import 'package:flutter/material.dart';
import 'dashboard_motion_icon.dart';
import 'dashboard_theme.dart';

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
    final theme = dashboardTheme(Theme.of(context));
    final c = theme.colorScheme;
    final type = theme.textTheme;
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    final greeting = name == null || name!.trim().isEmpty
        ? 'Welcome' : 'Hello, ${name!.trim()}';

    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Semantics(header: true, child: Text(title,
        style: type.titleMedium?.copyWith(fontWeight: FontWeight.w600,
          letterSpacing: -0.4))),
    );

    Widget iconTile(IconData icon, Color background, Color foreground,
        {double size = 38}) => Container(
      width: size, height: size,
      decoration: BoxDecoration(color: background,
        borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: DashboardMotionIcon(icon, color: foreground, size: 21),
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

    Widget tile((HomeAction, IconData, String, String) service) {
      final action = service.$1;
      final urgent = action == HomeAction.blood;
      final label = switch (action) {
        HomeAction.doctors => 'Find doctors',
        HomeAction.appointments => 'Appointments',
        HomeAction.reminders => 'Reminders',
        HomeAction.family => 'Family care',
        _ => service.$3,
      };
      return Semantics(button: true,
        child: panel(
          background: c.surface,
          radius: 14,
          actionKey: ValueKey('home-${action.name}'),
          onTap: () => onAction(action),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 78),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                iconTile(service.$2, urgent ? c.errorContainer : c.primaryContainer,
                  urgent ? c.onErrorContainer : c.onPrimaryContainer, size: 34),
                const SizedBox(height: 7),
                Text(label, textAlign: TextAlign.center,
                  style: type.labelMedium?.copyWith(fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      );
    }

    Widget serviceGrid(List<(HomeAction, IconData, String, String)> items) =>
      LayoutBuilder(builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = largeText ? 1
          : constraints.maxWidth >= 310 && scale <= 1.15 ? 3 : 2;
        const gap = 8.0;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final item in items)
            SizedBox(width: width, child: tile(item)),
        ]);
      });

    Widget recordCard(HomeAction action, IconData icon, String label,
        String subtitle) => panel(
      background: c.surface,
      radius: 16,
      onTap: () => onAction(action),
      child: Padding(padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          iconTile(icon, c.secondaryContainer, c.onSecondaryContainer, size: 34),
          const SizedBox(height: 8),
          Text(label, style: type.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        ]),
      ),
    );

    final gridServices = [
      for (final action in [
        HomeAction.doctors, HomeAction.appointments, HomeAction.blood,
        HomeAction.donate, HomeAction.prescriptions, HomeAction.reminders,
        HomeAction.facilities, HomeAction.family,
      ]) services.firstWhere((service) => service.$1 == action),
      (HomeAction.reports, Icons.folder_open_outlined, 'Medical reports',
        'Report storage is not verified in this build.'),
    ];
    final blood = services.firstWhere((s) => s.$1 == HomeAction.blood);
    final facilities = services.firstWhere((s) => s.$1 == HomeAction.facilities);

    return Theme(data: theme, child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(greeting, style: type.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700, letterSpacing: -0.6)),
          ])),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: unreadCount == null ? 'Appointment updates; unread count unavailable'
              : 'Appointment updates, $unreadCount unread',
            onPressed: () => onAction(HomeAction.notifications),
            icon: unreadCount != null && unreadCount! > 0
              ? Badge(label: Text('$unreadCount'), child: const DashboardMotionIcon(Icons.notifications_outlined))
              : const DashboardMotionIcon(Icons.notifications_outlined),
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
              child: const DashboardMotionIcon(Icons.person_outline),
            ),
          ),
        ]),
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          key: const ValueKey('home-location'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: locationBusy ? null : () => onAction(HomeAction.location),
          icon: const DashboardMotionIcon(Icons.location_on_outlined, size: 19),
          label: Text(locationBusy ? 'Finding location…' : city ?? 'Choose location'),
        )),
        if (locationStatus != null)
          Semantics(liveRegion: true, child: Text(locationStatus!)),
        OutlinedButton(
          key: const ValueKey('home-search'),
          style: OutlinedButton.styleFrom(
            backgroundColor: c.surfaceContainerLow,
            side: BorderSide(color: c.outlineVariant),
            minimumSize: const Size(48, 48), alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: () => onAction(HomeAction.search),
          child: Row(children: [
            DashboardMotionIcon(Icons.search, color: c.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(child: Text('Search doctors, hospitals & services',
              style: type.bodyMedium?.copyWith(color: c.onSurfaceVariant))),
          ]),
        ),
        const SizedBox(height: 12),

        // Direct access to the existing emergency confirmation route.
        panel(background: c.errorContainer, border: Colors.transparent,
          radius: 14, actionKey: const ValueKey('home-emergency'),
          onTap: () => onAction(HomeAction.emergency),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              iconTile(Icons.emergency_outlined, c.error, c.onError, size: 36),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Emergency assistance', style: type.titleSmall?.copyWith(
                  color: c.onErrorContainer, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text('Life-threatening emergency in India? Call 112. Do not wait for the app.',
                  style: type.bodySmall?.copyWith(color: c.onErrorContainer, fontWeight: FontWeight.w500)),
              ])),
              const SizedBox(width: 6),
              DashboardMotionIcon(Icons.chevron_right, color: c.onErrorContainer, size: 20),
            ]),
          )),
        const SizedBox(height: 12),

        // Compact editorial hero with a decorative, theme-aware medical motif.
        panel(background: c.surface, border: c.outlineVariant,
          radius: 20, child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('AI HEALTH ASSISTANT',
                    style: type.labelSmall?.copyWith(color: c.primary,
                      letterSpacing: 0.6, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Understand your health', style: type.titleLarge?.copyWith(
                    color: c.onSurface, fontWeight: FontWeight.w700,
                    letterSpacing: -0.4)),
                ])),
                if (!largeText) ...[
                  const SizedBox(width: 8),
                  ExcludeSemantics(child: SizedBox.square(dimension: 64,
                    child: Stack(alignment: Alignment.center, children: [
                      Container(width: 58, height: 58, decoration: BoxDecoration(
                        shape: BoxShape.circle, color: c.primaryContainer)),
                      DashboardMotionIcon(Icons.health_and_safety_outlined, size: 36, color: c.primary),
                      Positioned(top: 0, right: 0, child: DashboardMotionIcon(Icons.auto_awesome,
                        color: c.primary, size: 17)),
                    ]))),
                ],
              ]),
              const SizedBox(height: 5),
              Text('General health education. Not a diagnosis, treatment or emergency service.',
                style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('home-ai'),
                onPressed: () => onAction(HomeAction.ai),
                style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const DashboardMotionIcon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Ask AI')),
            ]),
          )),

        heading('Quick healthcare services'),
        serviceGrid(gridServices),
        const SizedBox(height: 8),
        Text(blood.$4, style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text(facilities.$4, style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 4),
        Text('Appointment access and report storage are not verified in this build.',
          style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),

        heading('Your health dashboard'),
        Text('Open your private records. No unverified counts are shown.',
          style: type.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, constraints) {
          const gap = 8.0;
          final width = largeText ? constraints.maxWidth : (constraints.maxWidth - gap) / 2;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            SizedBox(width: width, child: recordCard(HomeAction.appointments,
              Icons.event_outlined, 'Upcoming appointments', 'Check service access')),
            SizedBox(width: width, child: recordCard(HomeAction.reminders,
              Icons.alarm_outlined, 'Your medicine reminders', 'On this device')),
            SizedBox(width: width, child: recordCard(HomeAction.prescriptions,
              Icons.receipt_long_outlined, 'Your prescription records', 'View private records')),
            SizedBox(width: width, child: recordCard(HomeAction.blood,
              Icons.bloodtype_outlined, 'Your blood requests', 'Review private requests')),
          ]);
        }),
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
    )));
  }
}

enum HomeAction { doctors, appointments, blood, donate, ai, prescriptions,
  reminders, facilities, family, reports, emergency, profile, notifications,
  location, search }
