import 'package:flutter/material.dart';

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
          Icon(isBed ? Icons.local_hospital_outlined : Icons.event_available_outlined),
          const SizedBox(width: 8),
          Expanded(child: Text(isBed ? 'Hospital bed request' : 'Appointment ticket',
            style: theme.textTheme.titleMedium)),
        ]),
        const Divider(),
        Text(facility, style: theme.textTheme.headlineSmall),
        Text(service),
        if (timeLabel != null) Text(timeLabel!),
        const SizedBox(height: 12),
        Text(statusLabel, style: theme.textTheme.titleMedium),
        SelectableText('Reference: $reference'),
        if (!confirmed) const Text('This is not a confirmed booking.'),
        if (isBed) const Text('Contact the hospital directly to coordinate admission. In an emergency, call 112 in India immediately; do not wait for this request or travel solely on its status.'),
      ]),
    ));
  }
}
