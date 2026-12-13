import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';

enum GuideDestination { donors, requests, facilities, history, doctors, appointments, beds, prescriptions, carePlanner, reminders, ai, government, tracker }

class AppGuide extends StatefulWidget {
  const AppGuide({super.key});

  @override
  State<AppGuide> createState() => _AppGuideState();
}

class _AppGuideState extends State<AppGuide> {
  String language = 'English';
  String search = '';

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
      body: ListView(padding: const EdgeInsets.all(20), children: [
        CareBanner(eyebrow: 'AI HEALTH CARE', title: switch(language){'मराठी'=>'सेवा मार्गदर्शक','हिन्दी'=>'सेवा मार्गदर्शिका',_=>'Find your way'}, description: switch(language){'मराठी'=>'तुमच्या भाषेत सेवा शोधा.','हिन्दी'=>'अपनी भाषा में सेवाएँ खोजें।',_=>'Find healthcare features in your language.'}, icon:Icons.menu_book_outlined),
        const SizedBox(height:16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final name in guides.keys)
            ChoiceChip(label: Text(name), selected: language == name,
              onSelected: (_) => setState(() => language = name)),
        ]),
        const SizedBox(height: 16),
        TextField(
          maxLength: 80,
          onChanged: (value) => setState(() => search = value),
          decoration: InputDecoration(
            prefixIcon: const DashboardMotionIcon(Icons.search),
            labelText: switch (language) {
              'मराठी' => 'सेवा शोधा',
              'हिन्दी' => 'सेवा खोजें',
              _ => 'Search features',
            },
          ),
        ),
        if (matches.isEmpty) Text(switch (language) {
          'मराठी' => 'सेवा सापडली नाही.',
          'हिन्दी' => 'कोई सेवा नहीं मिली।',
          _ => 'No matching features.',
        }),
        for (final destination in matches)
          Card(child: ListTile(
            leading:const DashboardMotionIcon(Icons.arrow_circle_right_outlined),
            title: Text(entries[destination.index].$1),
            subtitle: Text(entries[destination.index].$2),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, destination),
          )),
      ]),
    );
  }
}
