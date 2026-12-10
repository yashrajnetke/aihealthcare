import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'push_settings.dart';
import 'auth_gate.dart';
import 'app_guide.dart';
import 'backend.dart';
import 'community_blood.dart';
import 'safety_share.dart';
import 'donor_area_map.dart';
import 'phone_access.dart';
import 'blood_push.dart';
import 'staging_firebase.dart';
import 'profile.dart';
import 'account_verification.dart';
import 'donation_history.dart';
import 'donors.dart';
import 'blood_requests.dart';
import 'blood_coordination.dart';
import 'directed_blood_requests.dart';
import 'blood_bank_finder.dart';
import 'health_chat.dart';
import 'health_tracker.dart';
import 'doctor_finder.dart';
import 'health_reminders.dart';
import 'reminder_backup.dart';
import 'private_care_planner.dart';
import 'prescription_records.dart';
import 'emergency_assistance.dart';
import 'visit_history.dart';
import 'appointments.dart';
import 'hospital_resources.dart';
import 'appointment_inbox.dart';
import 'hospital_bed_booking.dart';
import 'app_preferences.dart';
import 'official_health_services.dart';
import 'service_availability.dart';

// Keep the new Firestore path out of ordinary APKs until its rules have been
// reviewed in the target project. Staging builds exercise the real adapter.
const _reminderBackupEnabled = bool.fromEnvironment(
    'AIHC_REMINDER_BACKUP', defaultValue: aihcStaging);

void main() => runApp(const HealthApp());

class HealthApp extends StatefulWidget {
  const HealthApp({super.key, this.preferenceStore});
  final ThemePreferenceStore? preferenceStore;
  @override
  State<HealthApp> createState() => _HealthAppState();
}

class _HealthAppState extends State<HealthApp> {
  late final AppThemeController controller;
  @override
  void initState() {
    super.initState();
    controller = AppThemeController(widget.preferenceStore ?? DeviceThemePreferenceStore());
    controller.restore();
  }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => ThemeScope(controller: controller,
    child: ListenableBuilder(listenable: controller, builder: (context, _) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: aihcStaging ? 'AI Health Care Staging' : 'AI Health Care',
    builder: (context, child) => aihcStaging
        ? Banner(message: 'STAGING', location: BannerLocation.topEnd,
            child: child ?? const SizedBox.shrink())
        : child ?? const SizedBox.shrink(),
    theme: ThemeData(
      colorSchemeSeed: const Color(0xffd93259),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    ),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xffd93259), brightness: Brightness.dark, useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder())),
    themeMode: controller.mode,
    home: AuthGate(child: BloodPushSession(destination:(inbox)=>CommunityBlood(inbox:inbox),child:const Shell())),
  )));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int page = 0;
  final visited = <int>{0};
  static const titles = ['AI Health Care', 'Donor directory', 'Blood requests', 'AI assistant', 'My account'];

  void select(int index) {
    setState(() { page = index; visited.add(index); });
  }

  void open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void openServer(Widget screen, String feature, {Widget? alternative, String? alternativeLabel}) {
    if (serverWorkflowsEnabled) {
      open(screen);
    } else {
      open(ServiceUnavailableScreen(
        feature: feature,
        alternativeLabel: alternativeLabel,
        onAlternative: alternative == null ? null : () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => alternative)),
      ));
    }
  }

  void openReminders() {
    final backup = !_reminderBackupEnabled || Firebase.apps.isEmpty ? null
        : FirestoreReminderBackup(FirebaseAuth.instance, FirebaseFirestore.instance);
    open(HealthReminders(backup: backup));
  }

  Future<void> openGuide() async {
    final destination = await Navigator.of(context).push<GuideDestination>(
      MaterialPageRoute(builder: (_) => const AppGuide()),
    );
    if (!mounted) return;
    switch (destination) {
      case GuideDestination.donors: select(1);
      case GuideDestination.requests: select(2);
      case GuideDestination.facilities: open(const BloodBankFinder());
      case GuideDestination.history: open(const DonationHistory());
      case GuideDestination.doctors: open(const DoctorFinder());
      case GuideDestination.appointments: openServer(const Appointments(), 'Clinic appointments', alternative: const DoctorFinder(), alternativeLabel: 'Find doctors');
      case GuideDestination.beds: openServer(const HospitalBedBooking(), 'Hospital bed requests', alternative: const BloodBankFinder(), alternativeLabel: 'Find hospitals');
      case GuideDestination.prescriptions: open(const PrescriptionRecords(spark: !serverWorkflowsEnabled));
      case GuideDestination.carePlanner: open(const PrivateCarePlanner(spark: !serverWorkflowsEnabled));
      case GuideDestination.reminders: openReminders();
      case GuideDestination.ai: select(3);
      case GuideDestination.government: open(const OfficialHealthServices());
      case GuideDestination.tracker: open(const HealthTracker());
      case null: return;
    }
  }

  Widget action(IconData icon, String title, String subtitle, VoidCallback onTap) =>
      Card(child: ListTile(
        leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
        title: Text(title), subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right), onTap: onTap,
      ));

  Widget dashboard() {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        color: colors.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Need urgent help?', style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: colors.onErrorContainer, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('For a life-threatening emergency in India, call 112. Do not wait for an app response.',
              style: TextStyle(color: colors.onErrorContainer)),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('home-emergency'),
              onPressed: () => open(const EmergencyAssistance()),
              icon: const Icon(Icons.emergency_outlined),
              label: const Text('Emergency assistance'),
              style: FilledButton.styleFrom(backgroundColor: colors.error, foregroundColor: colors.onError),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      if (!serverWorkflowsEnabled) ...[
        const ServiceAvailabilityNotice(),
        const SizedBox(height: 12),
      ],
      Text('Blood donation', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.notification_important_outlined, 'Send a blood request', 'Invite matching volunteers and follow responses', () => openServer(const CommunityBlood(), 'Live volunteer matching', alternative: const BloodBankFinder(), alternativeLabel: 'Find blood banks')),
      action(Icons.share_location, 'Trusted contact location', 'Share a live location privately for 15 minutes', () => open(const SafetyShare())),
      action(Icons.inbox_outlined, 'Volunteer invitations', 'Manage alerts and respond to blood requests', () => openServer(const CommunityBlood(inbox:true), 'Volunteer invitations')),
      action(Icons.assignment_outlined, 'Prepare a blood request', 'Save and share a private request; not a live dispatch', () => select(2)),
      action(Icons.local_hospital_outlined, 'Blood banks and hospitals', 'Find nearby facilities; confirm stock directly', () => open(const BloodBankFinder())),
      action(Icons.send_outlined, 'Write to a verified blood bank', 'Send a blood request for staff review', () => openServer(const DirectedBloodRequests(), 'Direct blood bank requests', alternative: const BloodBankFinder(), alternativeLabel: 'Find blood banks')),
      action(Icons.volunteer_activism_outlined, 'Hospital blood requests', 'View matching hospital-approved requirements', () => openServer(const BloodCoordination(), 'Hospital blood coordination', alternative: const BloodBankFinder(), alternativeLabel: 'Find blood banks')),
      action(Icons.bloodtype_outlined, 'Find potential donors', 'Search by city and blood group', () => select(1)),
      action(Icons.map_outlined, 'Donor area map', 'See approximate areas shared by volunteers', () => openServer(const DonorAreaMap(), 'Donor area map', alternative: const BloodBankFinder(), alternativeLabel: 'Find facilities')),
      action(Icons.volunteer_activism_outlined, 'Volunteer as a donor', 'Manage your availability', () => select(1)),
      action(Icons.event_available, 'Book a donation appointment', 'Request a screening slot at a participating facility', () => openServer(const Appointments(donation:true), 'Donation appointments', alternative: const BloodBankFinder(), alternativeLabel: 'Find blood banks')),
      action(Icons.history, 'Donation history', 'Manage your personal records', () => open(const DonationHistory())),
      const SizedBox(height: 12),
      Text('Hospital and doctor care', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.health_and_safety_outlined, 'Government healthcare services', 'Official blood stock, Ayushman Bharat and ABHA information', () => open(const OfficialHealthServices())),
      action(Icons.local_hospital_outlined, 'Hospital availability', 'Check current hospital-reported resources', () => openServer(const HospitalResources(), 'Hospital availability', alternative: const BloodBankFinder(), alternativeLabel: 'Find hospitals')),
      action(Icons.bed_outlined, 'Hospital bed request', 'Request review by authorized hospital staff', () => openServer(const HospitalBedBooking(), 'Hospital bed requests', alternative: const BloodBankFinder(), alternativeLabel: 'Find hospitals')),
      action(Icons.event_available_outlined, 'Appointments', 'Request available clinic slots', () => openServer(const Appointments(), 'Clinic appointments', alternative: const DoctorFinder(), alternativeLabel: 'Find doctors')),
      action(Icons.notifications_active_outlined, 'Appointment updates', 'Review private appointment status notices', () => openServer(const AppointmentInbox(), 'Appointment updates')),
      action(Icons.medical_services_outlined, 'Find doctors', 'Search doctors and clinics on Maps', () => open(const DoctorFinder())),
      action(Icons.calendar_month_outlined, 'Hospital visit history', 'Manage your own past visits', () => open(const VisitHistory())),
      const SizedBox(height: 12),
      Text('Everyday health', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.chat_bubble_outline, 'AI health assistant', 'General health education; not emergency or diagnostic care', () => select(3)),
      action(Icons.calendar_month_outlined, 'Family and recurring care planner', 'Record confirmed care dates for yourself or family', () => open(const PrivateCarePlanner(spark: !serverWorkflowsEnabled))),
      action(Icons.receipt_long_outlined, 'Prescription records', 'Save and view your private self-reported records', () => open(const PrescriptionRecords(spark: !serverWorkflowsEnabled))),
      action(Icons.notifications_outlined, 'Health reminders', _reminderBackupEnabled ? 'Schedule on this device; optional account backup' : 'Schedule a private reminder on this device', openReminders),
      action(Icons.watch_outlined, 'Health tracker', 'Read synced steps and heart rate', () => open(const HealthTracker())),
      action(Icons.help_outline, 'App guide', 'English · मराठी · हिन्दी', openGuide),
      action(Icons.manage_accounts_outlined, 'Your profile', 'Personal details and verification', () => select(4)),
      const SizedBox(height: 12),
      Card(color: colors.primaryContainer, child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Every drop matters', style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Blood donation and personal health tools in one place.', style: TextStyle(color: colors.onPrimaryContainer)),
        ]),
      )),
      const SizedBox(height: 12),
      const Text('For urgent blood needs, contact your treating hospital directly. This app does not reserve blood or provide emergency dispatch.'),
    ]);
  }

  Widget account() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Icon(Icons.person, size: 64),
    const AccountVerification(),
    const ProfileEditor(),
    action(Icons.phone_android, 'Link verified phone', 'Add SMS sign-in to this account', () => open(const PhoneAccess(link:true))),
    if(Firebase.apps.isNotEmpty&&FirebaseAuth.instance.currentUser?.uid!=null)action(Icons.notifications_outlined,'Push notifications','Manage generic update alerts',()=>openServer(PushSettings(uid:FirebaseAuth.instance.currentUser!.uid), 'Push notifications')),
    if (ThemeScope.maybeOf(context) != null)
      action(Icons.palette_outlined, 'Appearance', 'System, light or dark theme', () => open(const AppearanceSettings())),
    action(Icons.event_available, 'Manage donation sessions', 'Publish slots and verify completed donations', () => openServer(const Appointments(providerView:true,donation:true), 'Staff donation scheduling')),
    action(Icons.bloodtype_outlined, 'Manage hospital blood requests', 'Authorized hospital staff only', () => openServer(const BloodCoordination(providerView: true), 'Staff blood requests')),
    action(Icons.local_hospital_outlined, 'Report hospital resources', 'Authorized hospital staff only', () => openServer(const HospitalResources(providerView: true), 'Staff resource reporting')),
    action(Icons.medical_services_outlined, 'Provider appointments', 'Authorized clinic accounts only', () => openServer(const Appointments(providerView: true), 'Staff appointments')),
    action(Icons.history, 'Donation history', 'View and manage personal records', () => open(const DonationHistory())),
    OutlinedButton.icon(onPressed: () async {
      try {
        await HealthBackend().logout();
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign out failed. Try again.')));
      }
    }, icon: const Icon(Icons.logout), label: const Text('Sign out')),
  ]);

  Widget screen(int index) => switch (index) {
    0 => dashboard(),
    1 => const DonorDirectory(),
    2 => const BloodRequests(),
    3 => serverWorkflowsEnabled ? const HealthChat() : Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('AI Health Assistant', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const Text('Online AI is not enabled in this build. No question is sent to the server.'),
        const SizedBox(height: 12),
        FilledButton(onPressed: openGuide, child: const Text('Open offline app guide')),
      ],
    ),
    _ => account(),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(titles[page]), actions: [
      IconButton(tooltip: 'Find a feature', icon: const Icon(Icons.search), onPressed: openGuide),
    ]),
    body: SafeArea(child: IndexedStack(index: page, children: [
      for (var index = 0; index < titles.length; index++)
        visited.contains(index)
          ? ListView(key: PageStorageKey<int>(index), padding: const EdgeInsets.all(20), children: [screen(index)])
          : const SizedBox.shrink(),
    ])),
    bottomNavigationBar: NavigationBar(selectedIndex: page, onDestinationSelected: select, destinations: const [
      NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
      NavigationDestination(icon: Icon(Icons.bloodtype_outlined), label: 'Donors'),
      NavigationDestination(icon: Icon(Icons.assignment_outlined), label: 'Request'),
      NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'AI Chat'),
      NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
    ]),
  );
}
