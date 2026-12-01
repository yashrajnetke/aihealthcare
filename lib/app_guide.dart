import 'package:flutter/material.dart';

enum GuideDestination { donors, requests, facilities, history }

class AppGuide extends StatefulWidget {
  const AppGuide({super.key});

  @override
  State<AppGuide> createState() => _AppGuideState();
}

class _AppGuideState extends State<AppGuide> {
  String language = 'English';

  static const guides = {
    'English': [
      ('Find donors', 'Search by city and blood group to see how many volunteers match.'),
      ('Prepare a request', 'Save the hospital, city, blood group and units. Review the details before sharing by text message.'),
      ('Find a blood bank', 'Open Maps to look up facilities in a city. Call the facility to confirm availability.'),
      ('Donation history', 'Record a past donation in your private account.'),
    ],
    'मराठी': [
      ('रक्तदाते शोधा', 'शहर आणि रक्तगट निवडा. तुमच्या शोधाशी जुळणाऱ्या स्वयंसेवकांची संख्या दिसेल.'),
      ('रक्ताची मागणी तयार करा', 'रुग्णालय, शहर, रक्तगट आणि युनिट्स नोंदवा. मेसेज पाठवण्यापूर्वी तपशील तपासा.'),
      ('रक्तपेढी शोधा', 'शहरातील रक्तपेढ्या शोधण्यासाठी नकाशा उघडा. रक्ताची उपलब्धता फोन करून तपासा.'),
      ('रक्तदानाची नोंद', 'आधी केलेल्या रक्तदानाची नोंद तुमच्या खाजगी खात्यात ठेवा.'),
    ],
    'हिन्दी': [
      ('रक्तदाता खोजें', 'शहर और रक्त समूह चुनें। खोज से मेल खाने वाले स्वयंसेवकों की संख्या दिखाई देगी।'),
      ('रक्त अनुरोध तैयार करें', 'अस्पताल, शहर, रक्त समूह और यूनिट दर्ज करें। संदेश भेजने से पहले विवरण जाँचें।'),
      ('ब्लड बैंक खोजें', 'शहर के ब्लड बैंक खोजने के लिए नक्शा खोलें। उपलब्धता की पुष्टि के लिए फोन करें।'),
      ('रक्तदान का रिकॉर्ड', 'अपने निजी खाते में पिछले रक्तदान का विवरण दर्ज करें।'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final entries = guides[language]!;
    return Scaffold(
      appBar: AppBar(title: Text(switch (language) {
        'मराठी' => 'वापर मार्गदर्शक',
        'हिन्दी' => 'उपयोग गाइड',
        _ => 'App guide',
      })),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, children: [
          for (final name in guides.keys)
            ChoiceChip(label: Text(name), selected: language == name,
              onSelected: (_) => setState(() => language = name)),
        ]),
        const SizedBox(height: 16),
        for (final destination in GuideDestination.values)
          Card(child: ListTile(
            title: Text(entries[destination.index].$1),
            subtitle: Text(entries[destination.index].$2),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pop(context, destination),
          )),
      ]),
    );
  }
}
