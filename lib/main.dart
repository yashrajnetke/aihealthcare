import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'push_settings.dart';
import 'auth_gate.dart';
import 'app_guide.dart';
import 'backend.dart';
import 'profile.dart';
import 'account_verification.dart';
import 'donation_history.dart';
import 'donors.dart';
import 'blood_requests.dart';
import 'directed_blood_requests.dart';
import 'blood_bank_finder.dart';
import 'health_chat.dart';
import 'health_tracker.dart';
import 'doctor_finder.dart';
import 'health_reminders.dart';
import 'emergency_assistance.dart';
import 'visit_history.dart';
import 'appointments.dart';
import 'appointment_inbox.dart';
import 'hospital_bed_booking.dart';
import 'app_preferences.dart';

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
    title: 'AI Health Care',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xffd93259),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    ),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xffd93259), brightness: Brightness.dark, useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder())),
    themeMode: controller.mode,
    home: const AuthGate(child: Shell()),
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
      Card(color: colors.primaryContainer, child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.favorite, color: colors.onPrimaryContainer, size: 42),
          const SizedBox(height: 12),
          Text('Every drop matters', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Blood donation and personal health tools in one place.', style: TextStyle(color: colors.onPrimaryContainer)),
        ]),
      )),
      const SizedBox(height: 12),
      Text('Blood donation', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.bloodtype_outlined, 'Find potential donors', 'Search by city and blood group', () => select(1)),
      action(Icons.volunteer_activism_outlined, 'Volunteer as a donor', 'Manage your availability', () => select(1)),
      action(Icons.send_outlined, 'Send blood bank request', 'Request review by a verified blood bank', () => open(const DirectedBloodRequests())),
      action(Icons.assignment_outlined, 'Prepare a blood request', 'Save and share request details', () => select(2)),
      action(Icons.local_hospital_outlined, 'Blood banks and hospitals', 'Nearby map or search by city', () => open(const BloodBankFinder())),
      action(Icons.history, 'Donation history', 'Manage your personal records', () => open(const DonationHistory())),
      const SizedBox(height: 12),
      Text('Health and account', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.medical_services_outlined, 'Find doctors', 'Search doctors and clinics on Maps', () => open(const DoctorFinder())),
      action(Icons.notifications_outlined, 'Health reminders', 'Schedule a private reminder on this device', () => open(const HealthReminders())),
      action(Icons.watch_outlined, 'Health tracker', 'Read synced steps and heart rate', () => open(const HealthTracker())),
      action(Icons.help_outline, 'App guide', 'English · मराठी · हिन्दी', openGuide),
      action(Icons.chat_bubble_outline, 'AI health assistant', 'General health education', () => select(3)),
      action(Icons.manage_accounts_outlined, 'Your profile', 'Personal details and verification', () => select(4)),
      action(Icons.event_available_outlined, 'Appointments', 'Request available clinic slots', () => open(const Appointments())),
      action(Icons.notifications_active_outlined, 'Appointment updates', 'Review private appointment status notices', () => open(const AppointmentInbox())),
      action(Icons.bed_outlined, 'Hospital bed booking', 'Request verified hospital bed review', () => open(const HospitalBedBooking())),
      action(Icons.calendar_month_outlined, 'Hospital visit history', 'Manage your own past visits', () => open(const VisitHistory())),
      action(Icons.emergency_outlined, 'Emergency assistance', 'Open emergency dialer or find hospitals', () => open(const EmergencyAssistance())),
      const SizedBox(height: 12),
      const Text('For urgent blood needs, contact your treating hospital directly. This app does not reserve blood or provide emergency dispatch.'),
    ]);
  }

  Widget account() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Icon(Icons.person, size: 64),
    const AccountVerification(),
    const ProfileEditor(),
    if(Firebase.apps.isNotEmpty&&FirebaseAuth.instance.currentUser?.uid!=null)action(Icons.notifications_outlined,'Push notifications','Manage generic update alerts',()=>open(PushSettings(uid:FirebaseAuth.instance.currentUser!.uid))),
    if (ThemeScope.maybeOf(context) != null)
      action(Icons.palette_outlined, 'Appearance', 'System, light or dark theme', () => open(const AppearanceSettings())),
    action(Icons.medical_services_outlined, 'Provider appointments', 'Authorized clinic accounts only', () => open(const Appointments(providerView: true))),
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
    3 => const HealthChat(),
    _ => account(),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(titles[page])),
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
