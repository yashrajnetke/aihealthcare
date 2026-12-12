import 'package:flutter/material.dart';

enum GuideDestination { donors, requests, facilities, history, doctors, appointments, beds, prescriptions, carePlanner, reminders, ai, government, tracker }

class AppGuide extends StatefulWidget {
  const AppGuide({super.key});

  @override
  State<AppGuide> createState() => _AppGuideState();
}

class _AppGuideState extends State<AppGuide> {
  String language = 'English';
  String search = '';
  final searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  static const featureIcons = [
    Icons.bloodtype_outlined, Icons.assignment_outlined,
    Icons.local_hospital_outlined, Icons.history, Icons.medical_services_outlined,
    Icons.event_available_outlined, Icons.bed_outlined, Icons.receipt_long_outlined,
    Icons.family_restroom, Icons.notifications_outlined, Icons.chat_bubble_outline,
    Icons.health_and_safety_outlined, Icons.watch_outlined,
  ];

  static const guides = {
    'English': [
      ('Find donors', 'Search by city and blood group to see how many volunteers match.'),
      ('Prepare a request', 'Save the hospital, city, blood group and units. Review the details before sharing by text message.'),
      ('Find a blood bank', 'Open Maps to look up facilities in a city. Call the facility to confirm availability.'),
      ('Donation history', 'Record a past donation in your private account.'),
      ('Find doctors', 'Search for doctors and clinics; confirm availability directly.'),
      ('Appointments', 'Open the clinic appointment screen.'),
      ('Hospital bed request', 'Open the hospital review request screen; this does not reserve a bed.'),
      ('Prescription records', 'Open your private, self-reported prescription records.'),
      ('Family care planner', 'Record care dates agreed with your healthcare provider.'),
      ('Health reminders', 'Set a general local reminder on your device.'),
      ('AI assistant', 'Ask general educational questions; not a diagnosis service.'),
      ('Government healthcare', 'Find official health service links.'),
      ('Health tracker', 'Read synced Health Connect data with consent.'),
    ],
    'मराठी': [
      ('रक्तदाते शोधा', 'शहर आणि रक्तगट निवडा. तुमच्या शोधाशी जुळणाऱ्या स्वयंसेवकांची संख्या दिसेल.'),
      ('रक्ताची मागणी तयार करा', 'रुग्णालय, शहर, रक्तगट आणि युनिट्स नोंदवा. मेसेज पाठवण्यापूर्वी तपशील तपासा.'),
      ('रक्तपेढी शोधा', 'शहरातील रक्तपेढ्या शोधण्यासाठी नकाशा उघडा. रक्ताची उपलब्धता फोन करून तपासा.'),
      ('रक्तदानाची नोंद', 'आधी केलेल्या रक्तदानाची नोंद तुमच्या खाजगी खात्यात ठेवा.'),
      ('डॉक्टर शोधा', 'डॉक्टर व दवाखाने शोधा; उपलब्धता थेट तपासा.'),
      ('अपॉइंटमेंट', 'दवाखान्यातील भेटीची विनंती उघडा.'),
      ('रुग्णालयातील बेड', 'बेडसाठी विनंती उघडा; बेड आरक्षित होत नाही.'),
      ('औषधांच्या चिठ्ठीची नोंद', 'स्वतः नोंदवलेल्या खाजगी चिठ्ठ्या पहा.'),
      ('कुटुंब आरोग्य नियोजन', 'डॉक्टरांनी ठरवलेल्या भेटींच्या तारखा नोंदवा.'),
      ('आरोग्य स्मरणपत्र', 'फोनवर सामान्य स्मरणपत्र ठेवा.'),
      ('AI सहाय्यक', 'सामान्य आरोग्यविषयक माहिती; निदान नाही.'),
      ('सरकारी आरोग्य सेवा', 'अधिकृत आरोग्य सेवांचे दुवे पहा.'),
      ('आरोग्य ट्रॅकर', 'संमतीने Health Connect मधील माहिती पहा.'),
    ],
    'हिन्दी': [
      ('रक्तदाता खोजें', 'शहर और रक्त समूह चुनें। खोज से मेल खाने वाले स्वयंसेवकों की संख्या दिखाई देगी।'),
      ('रक्त अनुरोध तैयार करें', 'अस्पताल, शहर, रक्त समूह और यूनिट दर्ज करें। संदेश भेजने से पहले विवरण जाँचें।'),
      ('ब्लड बैंक खोजें', 'शहर के ब्लड बैंक खोजने के लिए नक्शा खोलें। उपलब्धता की पुष्टि के लिए फोन करें।'),
      ('रक्तदान का रिकॉर्ड', 'अपने निजी खाते में पिछले रक्तदान का विवरण दर्ज करें।'),
      ('डॉक्टर खोजें', 'डॉक्टर और क्लिनिक खोजें; उपलब्धता सीधे जाँचें।'),
      ('अपॉइंटमेंट', 'क्लिनिक में मिलने का अनुरोध खोलें।'),
      ('अस्पताल में बेड', 'बेड का अनुरोध खोलें; बेड आरक्षित नहीं होता।'),
      ('दवा की पर्ची का रिकॉर्ड', 'अपने निजी, स्वयं दर्ज पर्ची रिकॉर्ड देखें।'),
      ('परिवार स्वास्थ्य योजना', 'चिकित्सक द्वारा तय की गई तारीखें दर्ज करें।'),
      ('स्वास्थ्य रिमाइंडर', 'फोन पर सामान्य रिमाइंडर सेट करें।'),
      ('AI सहायक', 'सामान्य स्वास्थ्य शिक्षा; निदान नहीं।'),
      ('सरकारी स्वास्थ्य सेवाएँ', 'आधिकारिक स्वास्थ्य सेवाओं के लिंक देखें।'),
      ('स्वास्थ्य ट्रैकर', 'सहमति से Health Connect का डेटा देखें।'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final entries = guides[language]!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final heading = switch (language) {
      'मराठी' => 'आपल्याला काय हवे आहे?',
      'हिन्दी' => 'आपको क्या चाहिए?',
      _ => 'What can we help you find?',
    };
    final description = switch (language) {
      'मराठी' => 'आरोग्य सेवा शोधा किंवा खालील पर्याय निवडा.',
      'हिन्दी' => 'स्वास्थ्य सेवाएँ खोजें या नीचे दिए विकल्प चुनें।',
      _ => 'Search for a health service or choose an option below.',
    };
    final query = search.trim().toLowerCase();
    final matches = GuideDestination.values.where((destination) {
      final i = destination.index;
      return guides.values.any((items) =>
        items[i].$1.toLowerCase().contains(query) ||
        items[i].$2.toLowerCase().contains(query));
    }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(switch (language) {
        'मराठी' => 'वापर मार्गदर्शक',
        'हिन्दी' => 'उपयोग गाइड',
        _ => 'App guide',
      })),
      body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        Card(
          color: colors.primaryContainer,
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.explore_outlined, color: colors.onPrimaryContainer, size: 30),
              const SizedBox(height: 8),
              Text(heading, style: theme.textTheme.titleLarge?.copyWith(
                color: colors.onPrimaryContainer, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(description, style: TextStyle(color: colors.onPrimaryContainer)),
            ]),
          ),
        ),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final name in guides.keys)
            ChoiceChip(label: Text(name), selected: language == name,
              onSelected: (_) => setState(() => language = name)),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: searchController,
          textInputAction: TextInputAction.search,
          maxLength: 80,
          onChanged: (value) => setState(() => search = value),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            filled: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            suffixIcon: search.isEmpty ? null : IconButton(
              tooltip: switch (language) {
                'मराठी' => 'शोध मिटवा',
                'हिन्दी' => 'खोज साफ करें',
                _ => 'Clear search',
              },
              onPressed: () {
                searchController.clear();
                setState(() => search = '');
              },
              icon: const Icon(Icons.clear),
            ),
            labelText: switch (language) {
              'मराठी' => 'सेवा शोधा',
              'हिन्दी' => 'सेवा खोजें',
              _ => 'Search features',
            },
          ),
        ),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(children: [
              Icon(Icons.search_off, size: 40, color: colors.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(switch (language) {
                'मराठी' => 'सेवा सापडली नाही.',
                'हिन्दी' => 'कोई सेवा नहीं मिली।',
                _ => 'No matching features.',
              }, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            ]),
          ),
        if (matches.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(switch (language) {
              'मराठी' => 'उपलब्ध पर्याय: ${matches.length}',
              'हिन्दी' => 'उपलब्ध विकल्प: ${matches.length}',
              _ => '${matches.length} available options',
            }, style: theme.textTheme.labelLarge),
          ),
        for (final destination in matches)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              leading: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(featureIcons[destination.index], color: colors.onSecondaryContainer),
                ),
              ),
              title: Text(entries[destination.index].$1,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              subtitle: Text(entries[destination.index].$2),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, destination),
            ),
          ),
      ])),
    );
  }
}
