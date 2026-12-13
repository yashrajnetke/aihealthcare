import 'package:flutter/material.dart';
import 'dashboard_motion_icon.dart';

/// Displays the actual server status, never a locally invented booking.
class HospitalBookingTicket extends StatelessWidget {
  const HospitalBookingTicket({super.key, required this.reference,
    required this.facility, required this.service, required this.status,
    this.timeLabel, this.isBed = false});
  final String reference, facility, service, status;
  final String? timeLabel;
  final bool isBed;

  bool get confirmed => isBed ? ['hospitalConfirmed','admitted'].contains(status) : status == 'confirmed';
  String get statusLabel => switch (status) {
    'hospitalConfirmed' when isBed => 'Hospital confirmed',
    'confirmed' when !isBed => 'Provider confirmed',
    'requested' => 'Awaiting confirmation',
    'declined' => 'Declined',
    'expired' => 'Request expired',
    'admitted' when isBed => 'Admission recorded by hospital',
    'released' when isBed => 'Reservation released by hospital',
    'canceled' || 'providerCanceled' => 'Canceled',
    _ => 'Status unverified',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          DashboardMotionIcon(isBed ? Icons.local_hospital_outlined : Icons.event_available_outlined,color:theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(isBed ? 'Hospital bed request' : 'Appointment ticket',
            style: theme.textTheme.titleMedium)),
        ]),
        const Divider(),
        Text(facility, style: theme.textTheme.headlineSmall),
        const SizedBox(height:6),
        Text(service),
        if (timeLabel != null) Text(timeLabel!),
        const SizedBox(height: 12),
        DecoratedBox(decoration:BoxDecoration(color:theme.colorScheme.secondaryContainer,borderRadius:BorderRadius.circular(12)),child:Padding(padding:const EdgeInsets.all(12),child:Text(statusLabel,style:theme.textTheme.titleMedium?.copyWith(color:theme.colorScheme.onSecondaryContainer)))),
        const SizedBox(height:8),
        SelectableText('Reference: $reference'),
        if (!confirmed) const Text('This is not a confirmed booking.'),
        if (isBed) const Text('Contact the hospital directly to coordinate admission. In an emergency, call 112 in India immediately; do not wait for this request or travel solely on its status.'),
      ]),
    ));
  }
}
