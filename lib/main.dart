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
import 'patient_home.dart';
import 'aihc_brand.dart';
import 'dashboard_motion_icon.dart';
import 'dashboard_theme.dart';
import 'auth_theme.dart';
import 'care_screen_components.dart';
import 'location_field.dart';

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
  static const titles = ['AI Health Care', 'Explore', 'Activity', 'AI assistant', 'My account'];
  // Keep internal tab identities stable while displaying AI before Activity.
  static const navPages = [0, 1, 3, 2, 4];
  String? homeCity;

  Widget carePage(String title, Widget child) {
    final theme = authTheme(Theme.of(context));
    return Theme(data: theme, child: Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(title: Text(title), backgroundColor: theme.colorScheme.surfaceContainerLowest,
        foregroundColor: theme.colorScheme.onSurface),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20),
        children: [Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: child))])),
    ));
  }

  void openDonors() => open(carePage('Donor directory', const DonorDirectory()));

  void openPrivateBlood() => open(carePage('Blood requests', const BloodRequests()));

  Future<void> chooseHomeLocation() async {
    final controller = TextEditingController(text: homeCity);
    final result = await showDialog<String>(context: context, builder: (context) =>
      AlertDialog(title: const Text('Your location'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Choose a city or use device location once. This selection is not saved to your account.'),
            const SizedBox(height: 12),
            LocationField(controller: controller, label: 'City'),
          ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Use city')),
        ],
      ));
    // The dialog may still be animating when its result is returned.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    controller.dispose();
    if (mounted && result != null && result.isNotEmpty) {
      setState(() => homeCity = result);
    }
  }

  void homeUnavailable(String title, String explanation, {VoidCallback? alternative}) {
    open(Scaffold(appBar: AppBar(title: Text(title)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
        const Icon(Icons.info_outline, size: 40),
        const SizedBox(height: 12),
        Text(explanation),
        if (alternative != null) OutlinedButton(onPressed: () {
          Navigator.of(context).pop();
          alternative();
        }, child: const Text('Find doctors')),
      ]))));
  }

  // Spark must not be treated as proof that callable services are deployed.
  // The staging flag alone is not proof either; the destination handles errors.
  void homeServer(Widget Function() screen, String title, {VoidCallback? alternative}) {
    if (aihcStaging) {
      open(screen());
    } else {
      if (title == 'Appointments') {
        open(carePage(title, AppointmentUnavailableContent(
          explanation: 'Live booking access is not verified for this build. No operation has been submitted.',
          onFindDoctors: alternative == null ? null : () {
            Navigator.of(context).pop();
            alternative();
          })));
      } else {
        homeUnavailable(title,
          'Live server access is not verified for this Spark build. No operation has been submitted.',
          alternative: alternative);
      }
    }
  }

  void homeAction(HomeAction action) {
    switch (action) {
      case HomeAction.doctors: open(const DoctorFinder());
      case HomeAction.appointments: homeServer(() => const Appointments(),
        'Appointments', alternative: () => open(const DoctorFinder()));
      case HomeAction.blood: openPrivateBlood();
      case HomeAction.donate: openDonors();
      case HomeAction.ai: select(3);
      case HomeAction.prescriptions: open(const PrescriptionRecords());
      case HomeAction.reminders: openReminders();
      case HomeAction.facilities: open(const BloodBankFinder());
      case HomeAction.family: open(const PrivateCarePlanner());
      case HomeAction.reports: open(const MedicalReportsUnavailable());
      case HomeAction.emergency: open(const EmergencyAssistance());
      case HomeAction.profile: select(4);
      case HomeAction.notifications: homeServer(() => const AppointmentInbox(), 'Appointment updates');
      case HomeAction.location: chooseHomeLocation();
      case HomeAction.search: openGuide();
    }
  }

  Widget home() {
    final user = Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
    return PatientHome(onAction: homeAction, name: user?.displayName,
      photoUrl: user?.photoURL, city: homeCity);
  }

  Widget activity() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text('Your healthcare activity', style: Theme.of(context).textTheme.headlineSmall),
    action(Icons.event_available_outlined, 'Appointments', 'Check appointment access',
      () => homeAction(HomeAction.appointments)),
    action(Icons.notifications_outlined, 'Appointment updates', 'Review private updates',
      () => homeAction(HomeAction.notifications)),
    action(Icons.assignment_outlined, 'Blood requests', 'Prepare and review private requests',
      openPrivateBlood),
    action(Icons.alarm_outlined, 'Health reminders', 'Manage local reminders', openReminders),
    action(Icons.receipt_long_outlined, 'Prescriptions', 'View private records',
      () => open(const PrescriptionRecords())),
    action(Icons.history, 'Donation history', 'Manage your donation records',
      () => open(const DonationHistory())),
    action(Icons.calendar_month_outlined, 'Hospital visit history', 'Manage your past visits',
      () => open(const VisitHistory())),
  ]);

  void select(int index) {
    setState(() { page = index; visited.add(index); });
  }

  void open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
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
      case GuideDestination.donors: openDonors();
      case GuideDestination.requests: openPrivateBlood();
      case GuideDestination.facilities: open(const BloodBankFinder());
      case GuideDestination.history: open(const DonationHistory());
      case GuideDestination.doctors: open(const DoctorFinder());
      case GuideDestination.appointments: open(const Appointments());
      case GuideDestination.beds: open(const HospitalBedBooking());
      case GuideDestination.prescriptions: open(const PrescriptionRecords());
      case GuideDestination.carePlanner: open(const PrivateCarePlanner());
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
      Text('Blood donation', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.notification_important_outlined, 'Send a blood request', 'Invite matching volunteers and follow responses', () => open(const CommunityBlood())),
      action(Icons.share_location, 'Trusted contact location', 'Share a live location privately for 15 minutes', () => open(const SafetyShare())),
      action(Icons.inbox_outlined, 'Volunteer invitations', 'Manage alerts and respond to blood requests', () => open(const CommunityBlood(inbox:true))),
      action(Icons.assignment_outlined, 'Prepare a blood request', 'Save and share a private request; not a live dispatch', () => openPrivateBlood()),
      action(Icons.local_hospital_outlined, 'Blood banks and hospitals', 'Find nearby facilities; confirm stock directly', () => open(const BloodBankFinder())),
      action(Icons.send_outlined, 'Write to a verified blood bank', 'Send a blood request for staff review', () => open(const DirectedBloodRequests())),
      action(Icons.volunteer_activism_outlined, 'Hospital blood requests', 'View matching hospital-approved requirements', () => open(const BloodCoordination())),
      action(Icons.bloodtype_outlined, 'Find potential donors', 'Search by city and blood group', () => openDonors()),
      action(Icons.map_outlined, 'Donor area map', 'See approximate areas shared by volunteers', () => open(const DonorAreaMap())),
      action(Icons.volunteer_activism_outlined, 'Volunteer as a donor', 'Manage your availability', () => openDonors()),
      action(Icons.event_available, 'Book a donation appointment', 'Request a screening slot at a participating facility', () => open(const Appointments(donation:true))),
      action(Icons.history, 'Donation history', 'Manage your personal records', () => open(const DonationHistory())),
      const SizedBox(height: 12),
      Text('Hospital and doctor care', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.health_and_safety_outlined, 'Government healthcare services', 'Official blood stock, Ayushman Bharat and ABHA information', () => open(const OfficialHealthServices())),
      action(Icons.local_hospital_outlined, 'Hospital availability', 'Check current hospital-reported resources', () => open(const HospitalResources())),
      action(Icons.bed_outlined, 'Hospital bed request', 'Request review by authorized hospital staff', () => open(const HospitalBedBooking())),
      action(Icons.event_available_outlined, 'Appointments', 'Request available clinic slots', () => open(const Appointments())),
      action(Icons.notifications_active_outlined, 'Appointment updates', 'Review private appointment status notices', () => open(const AppointmentInbox())),
      action(Icons.medical_services_outlined, 'Find doctors', 'Search doctors and clinics on Maps', () => open(const DoctorFinder())),
      action(Icons.calendar_month_outlined, 'Hospital visit history', 'Manage your own past visits', () => open(const VisitHistory())),
      const SizedBox(height: 12),
      Text('Everyday health', style: Theme.of(context).textTheme.titleLarge),
      action(Icons.chat_bubble_outline, 'AI health assistant', 'General health education; not emergency or diagnostic care', () => select(3)),
      action(Icons.calendar_month_outlined, 'Family and recurring care planner', 'Record confirmed care dates for yourself or family', () => open(const PrivateCarePlanner())),
      action(Icons.receipt_long_outlined, 'Prescription records', 'Save and view your private self-reported records', () => open(const PrescriptionRecords())),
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

  Widget profileSetting(IconData icon,String title,String subtitle,VoidCallback onTap) =>
    ListTile(leading:DashboardMotionIcon(icon),title:Text(title),subtitle:Text(subtitle),
      trailing:const Icon(Icons.chevron_right),onTap:onTap);

  Widget account() => Theme(data: authTheme(Theme.of(context)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const ProfileEditor(),
    const SizedBox(height:24),
    const CareSectionTitle('Account settings'),
    const SizedBox(height:10),
    Card(child: Column(children:[
    profileSetting(Icons.phone_android, 'Link verified phone', 'Add SMS sign-in to this account', () => open(const PhoneAccess(link:true))),
    if(Firebase.apps.isNotEmpty&&FirebaseAuth.instance.currentUser?.uid!=null)profileSetting(Icons.notifications_outlined,'Push notifications','Manage generic update alerts',()=>open(PushSettings(uid:FirebaseAuth.instance.currentUser!.uid))),
    if (ThemeScope.maybeOf(context) != null)
      profileSetting(Icons.palette_outlined, 'Appearance', 'System, light or dark theme', () => open(const AppearanceSettings())),
    ])),
    const SizedBox(height:20),
    const CareSectionTitle('Healthcare services'),
    const SizedBox(height:10),
    action(Icons.event_available, 'Manage donation sessions', 'Publish slots and verify completed donations', () => open(const Appointments(providerView:true,donation:true))),
    action(Icons.bloodtype_outlined, 'Manage hospital blood requests', 'Authorized hospital staff only', () => open(const BloodCoordination(providerView: true))),
    action(Icons.local_hospital_outlined, 'Report hospital resources', 'Authorized hospital staff only', () => open(const HospitalResources(providerView: true))),
    action(Icons.medical_services_outlined, 'Provider appointments', 'Authorized clinic accounts only', () => open(const Appointments(providerView: true))),
    action(Icons.history, 'Donation history', 'View and manage personal records', () => open(const DonationHistory())),
    OutlinedButton.icon(onPressed: () async {
      try {
        await HealthBackend().logout();
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign out failed. Try again.')));
      }
    }, icon: const Icon(Icons.logout), label: const Text('Sign out')),
  ]));

  Widget screen(int index) => switch (index) {
    0 => home(),
    1 => dashboard(),
    2 => activity(),
    3 => const HealthChat(),
    _ => account(),
  };

  @override
  Widget build(BuildContext context) {
    final theme = dashboardTheme(Theme.of(context));
    final colors = theme.colorScheme;
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    return Scaffold(
      backgroundColor: page == 0 || page == 4 ? colors.surfaceContainerLowest : null,
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        title: page == 0
          ? Row(children: [
              const AihcLogo(size: 34),
              const SizedBox(width: 9),
              Expanded(child: Text(titles[page], style: theme.textTheme.titleMedium
                ?.copyWith(fontSize: 18, fontWeight: FontWeight.w600))),
            ])
          : Text(titles[page]),
        actions: [
          IconButton(tooltip: 'Find a feature', icon: const DashboardMotionIcon(Icons.search), onPressed: openGuide),
        ],
      ),
      body: SafeArea(child: IndexedStack(index: page, children: [
        for (var index = 0; index < titles.length; index++)
          visited.contains(index)
            ? ListView(key: PageStorageKey<int>(index), padding: EdgeInsets.fromLTRB(
                20, index == 0 ? 8 : 20, 20, 20), children: [screen(index)])
            : const SizedBox.shrink(),
      ])),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(color: colors.surface,
          border: Border(top: BorderSide(color: colors.outlineVariant))),
        child: NavigationBarTheme(data: theme.navigationBarTheme, child: NavigationBar(
          backgroundColor: colors.surface,
          elevation: 0,
          height: largeText ? 88 : 68,
          indicatorColor: colors.primaryContainer,
          indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          selectedIndex: navPages.indexOf(page),
          onDestinationSelected: (index) => select(navPages[index]),
          destinations: [
            NavigationDestination(icon: DashboardMotionIcon(Icons.home_outlined), selectedIcon: DashboardMotionIcon(Icons.home, selected: page == 0), label: 'Home'),
            NavigationDestination(icon: DashboardMotionIcon(Icons.explore_outlined), selectedIcon: DashboardMotionIcon(Icons.explore, selected: page == 1), label: 'Explore'),
            NavigationDestination(icon: DashboardMotionIcon(Icons.chat_bubble_outline), selectedIcon: DashboardMotionIcon(Icons.chat_bubble, selected: page == 3), label: 'AI Assistant'),
            NavigationDestination(icon: DashboardMotionIcon(Icons.assignment_outlined), selectedIcon: DashboardMotionIcon(Icons.assignment, selected: page == 2), label: 'Activity'),
            NavigationDestination(icon: DashboardMotionIcon(Icons.person_outline), selectedIcon: DashboardMotionIcon(Icons.person, selected: page == 4), label: 'Profile'),
          ],
        )),
      ),
    );
  }
}
