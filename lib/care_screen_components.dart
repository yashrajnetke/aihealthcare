import 'package:flutter/material.dart';
import 'dashboard_motion_icon.dart';
import 'auth_theme.dart';

class CareBanner extends StatelessWidget {
  const CareBanner({super.key, required this.eyebrow, required this.title,
    required this.description, required this.icon});
  final String eyebrow, title, description;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme, t = theme.textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.primaryContainer,
        borderRadius: BorderRadius.circular(20)),
      child: Padding(padding: const EdgeInsets.all(16),
        child: LayoutBuilder(builder: (context, limits) {
          final art = limits.maxWidth >= 240 && MediaQuery.textScalerOf(context).scale(14) <= 18;
          return Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(eyebrow, style: t.labelSmall?.copyWith(color: c.primary, letterSpacing: .6)),
              const SizedBox(height: 6),
              Text(title, style: t.headlineSmall?.copyWith(color: c.onPrimaryContainer)),
              const SizedBox(height: 6),
              Text(description, style: t.bodyMedium?.copyWith(color: c.onPrimaryContainer)),
            ])),
            if (art) ...[
              const SizedBox(width: 12),
              ExcludeSemantics(child: Container(width: 64, height: 64,
                decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                child: Center(child: DashboardMotionIcon(icon, color: c.primary, size: 34)))),
            ],
          ]);
        })),
    );
  }
}

class CareNotice extends StatelessWidget {
  const CareNotice({super.key, required this.title, required this.message,
    this.urgent = false});
  final String title, message;
  final bool urgent;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    final color = urgent ? c.onErrorContainer : c.onSecondaryContainer;
    return DecoratedBox(
      decoration: BoxDecoration(color: urgent ? c.errorContainer : c.secondaryContainer,
        borderRadius: BorderRadius.circular(14)),
      child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(urgent ? Icons.emergency_outlined : Icons.info_outline, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: theme.textTheme.titleSmall?.copyWith(color: color))),
          ]),
          const SizedBox(height: 6),
          Text(message, style: theme.textTheme.bodyMedium?.copyWith(color: color)),
        ])),
    );
  }
}

class CareSectionTitle extends StatelessWidget {
  const CareSectionTitle(this.label, {super.key});
  final String label;
  @override Widget build(BuildContext context) => Text(label,
    style: Theme.of(context).textTheme.titleMedium);
}

/// Explicit single selection, with no preselected or inferred blood group.
class CareBloodGroups extends StatelessWidget {
  const CareBloodGroups({super.key, required this.label, required this.groups,
    required this.value, required this.onChanged, this.error});
  final String label;
  final List<String> groups;
  final String? value, error;
  final ValueChanged<String?>? onChanged;
  @override Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(label, style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      LayoutBuilder(builder: (context, limits) {
        final columns = limits.maxWidth >= 280 && MediaQuery.textScalerOf(context).scale(14) <= 18 ? 4 : 2;
        final width = (limits.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final group in groups)
            SizedBox(width: width, child: ChoiceChip(
              label: Center(child: Text(group)),
              selected: value == group,
              showCheckmark: false,
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                color: value == group ? c.onPrimaryContainer : c.onSurface),
              selectedColor: c.primaryContainer,
              backgroundColor: c.surface,
              side: BorderSide(color: value == group ? c.primary : c.outline),
              padding: const EdgeInsets.symmetric(vertical: 10),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onSelected: onChanged == null ? null : (selected) => onChanged!(selected ? group : null),
            )),
        ]);
      }),
      if (error != null) Padding(padding: const EdgeInsets.only(top: 6),
        child: Text(error!, style: theme.textTheme.bodySmall?.copyWith(color: c.error))),
    ]);
  }
}

class AppointmentUnavailableContent extends StatelessWidget {
  const AppointmentUnavailableContent({super.key, required this.explanation, this.onFindDoctors});
  final String explanation;
  final VoidCallback? onFindDoctors;
  @override Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const CareBanner(eyebrow: 'YOUR HEALTHCARE', title: 'Manage your appointments',
        description: 'Clinic requests and confirmed appointments.', icon: Icons.calendar_month_outlined),
      const SizedBox(height: 16),
      Card(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Icon(Icons.event_busy_outlined, size: 42, color: theme.colorScheme.primary),
          const SizedBox(height: 14),
          Text('Appointments unavailable', textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(explanation, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          if (onFindDoctors != null) ...[
            const SizedBox(height: 18),
            FilledButton(onPressed: onFindDoctors, child: const Text('Find doctors')),
          ],
          const SizedBox(height: 12),
          Text('Contact your clinic directly for booking. This screen has not submitted an appointment.',
            textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ]))),
    ]);
  }
}

class CareScreen extends StatelessWidget {
  const CareScreen({super.key, required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override Widget build(BuildContext context) {
    final theme = authTheme(Theme.of(context));
    return Theme(data: theme, child: Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(title: Text(title), backgroundColor: theme.colorScheme.surfaceContainerLowest,
        foregroundColor: theme.colorScheme.onSurface),
      body: SafeArea(child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(20),
        child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))))),
    ));
  }
}

class MedicalReportsUnavailable extends StatelessWidget {
  const MedicalReportsUnavailable({super.key});
  @override Widget build(BuildContext context) => const CareScreen(title: 'Medical reports', children: [
    CareBanner(eyebrow: 'YOUR HEALTH RECORDS', title: 'Medical documents',
      description: 'Manage your healthcare records.', icon: Icons.description_outlined),
    SizedBox(height: 16),
    CareNotice(title: 'Reports unavailable',
      message: 'Secure medical report storage is not verified in this build. No records are shown or uploaded.'),
  ]);
}
