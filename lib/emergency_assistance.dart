import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:url_launcher/url_launcher.dart';
import 'blood_bank_finder.dart';

const indiaEmergencyNumber = '112';
Uri indiaEmergencyDialUri() => Uri(scheme: 'tel', path: indiaEmergencyNumber);

Future<bool> _openDialer(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

class EmergencyAssistance extends StatefulWidget {
  const EmergencyAssistance({super.key, this.openDialer = _openDialer});
  final Future<bool> Function(Uri) openDialer;
  @override State<EmergencyAssistance> createState() => _EmergencyAssistanceState();
}

enum _EmergencyText { title, heading, urgent, dial, outside, waiting, facilities, limits, confirmTitle, confirmBody, cancel, open, opened, failed, manual }

const _emergencyMessages = <String, List<String>>{
  "English": [
    "Emergency assistance",
    "Get immediate help",
    "For a serious or life-threatening emergency, contact emergency services immediately. Do not wait for a donor match, AI answer or map result.",
    "Open 112 dialer (India)",
    "Outside India, use the emergency number for your current country.",
    "Waiting for your confirmation or phone dialer…",
    "Find hospitals and blood banks",
    "This app does not dispatch ambulances, reserve blood or send emergency alerts.",
    "Emergency services in India",
    "Open the phone dialer with 112? You must place the call yourself. Only use this number for actual emergencies in India.",
    "Cancel",
    "Open dialer",
    "Dialer opened. This app cannot confirm that a call was made.",
    "Could not confirm the dialer opened. Open your phone app and dial 112 if you are in India.",
    "In India, you can also open your phone app and dial 112 directly. Do not wait for this app.",
  ],
  "मराठी": [
    "आपत्कालीन मदत",
    "तात्काळ मदत मिळवा",
    "गंभीर किंवा जीवघेण्या आपत्कालीन परिस्थितीत तात्काळ आपत्कालीन सेवांशी संपर्क साधा. रक्तदाता, AI उत्तर किंवा नकाशाच्या निकालाची वाट पाहू नका.",
    "112 डायलर उघडा (भारत)",
    "भारताबाहेर तुम्ही ज्या देशात आहात तेथील आपत्कालीन क्रमांक वापरा.",
    "तुमच्या पुष्टीची किंवा फोन डायलरची प्रतीक्षा…",
    "रुग्णालये आणि रक्तपेढ्या शोधा",
    "हे अ‍ॅप रुग्णवाहिका पाठवत नाही, रक्त आरक्षित करत नाही किंवा आपत्कालीन सूचना पाठवत नाही.",
    "भारतातील आपत्कालीन सेवा",
    "112 क्रमांकासह फोन डायलर उघडायचा? कॉल तुम्हालाच करावा लागेल. भारतातील प्रत्यक्ष आपत्कालीन परिस्थितीतच हा क्रमांक वापरा.",
    "रद्द करा",
    "डायलर उघडा",
    "डायलर उघडला. कॉल झाला की नाही हे अ‍ॅप पडताळू शकत नाही.",
    "डायलर उघडल्याची खात्री झाली नाही. भारतात असाल तर फोन अ‍ॅप उघडून 112 डायल करा.",
    "भारतात तुम्ही थेट फोन अ‍ॅप उघडून 112 डायल करू शकता. या अ‍ॅपची वाट पाहू नका.",
  ],
  "हिन्दी": [
    "आपातकालीन सहायता",
    "तुरंत सहायता प्राप्त करें",
    "गंभीर या जानलेवा आपातकाल में तुरंत आपातकालीन सेवाओं से संपर्क करें। रक्तदाता, AI उत्तर या नक्शे के परिणाम की प्रतीक्षा न करें।",
    "112 डायलर खोलें (भारत)",
    "भारत से बाहर अपने वर्तमान देश का आपातकालीन नंबर उपयोग करें।",
    "आपकी पुष्टि या फोन डायलर की प्रतीक्षा…",
    "अस्पताल और ब्लड बैंक खोजें",
    "यह ऐप एम्बुलेंस नहीं भेजता, रक्त आरक्षित नहीं करता और आपातकालीन अलर्ट नहीं भेजता।",
    "भारत में आपातकालीन सेवाएँ",
    "112 नंबर के साथ फोन डायलर खोलें? कॉल आपको स्वयं करना होगा। भारत में वास्तविक आपातकाल में ही यह नंबर इस्तेमाल करें।",
    "रद्द करें",
    "डायलर खोलें",
    "डायलर खुल गया। ऐप पुष्टि नहीं कर सकता कि कॉल किया गया।",
    "डायलर खुलने की पुष्टि नहीं हुई। यदि भारत में हैं तो फोन ऐप खोलकर 112 डायल करें।",
    "भारत में आप सीधे फोन ऐप खोलकर 112 डायल कर सकते हैं। इस ऐप की प्रतीक्षा न करें।",
  ],
};

class _EmergencyAssistanceState extends State<EmergencyAssistance> {
  String language = 'English';
  String text(_EmergencyText key) => _emergencyMessages[language]![key.index];
  bool busy = false;
  String status = '';

  Future<void> dial() async {
    if (busy) return;
    setState(() { busy = true; status = ''; });
    try {
      final confirmed = await showDialog<bool>(context: context, useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: Text(text(_EmergencyText.confirmTitle)),
          content: Text(text(_EmergencyText.confirmBody)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(text(_EmergencyText.cancel))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(text(_EmergencyText.open))),
          ],
        ));
      if (!mounted || confirmed != true) return;
      final opened = await widget.openDialer(indiaEmergencyDialUri()).timeout(const Duration(seconds: 10));
      if (mounted) setState(() => status = opened
        ? text(_EmergencyText.opened)
        : text(_EmergencyText.failed));
    } catch (_) {
      if (mounted) setState(() => status = text(_EmergencyText.failed));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(text(_EmergencyText.title))),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final name in _emergencyMessages.keys)
          ChoiceChip(label: Text(name), selected: language == name,
            onSelected: busy ? null : (_) => setState(() { language = name; status = ''; })),
      ]),
      const SizedBox(height: 8),
      CareNotice(title:text(_EmergencyText.heading),message:text(_EmergencyText.urgent),urgent:true),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: busy ? null : dial, style:FilledButton.styleFrom(backgroundColor:Theme.of(context).colorScheme.error,foregroundColor:Theme.of(context).colorScheme.onError), icon: const DashboardMotionIcon(Icons.phone_outlined),
        label: Text(text(_EmergencyText.dial))),
      const SizedBox(height:12),
      Text(text(_EmergencyText.outside)),
      Text(text(_EmergencyText.manual)),
      if (busy) Semantics(liveRegion: true, child: Text(text(_EmergencyText.waiting))),
      if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
      const Divider(),
      OutlinedButton.icon(onPressed: busy ? null : () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const BloodBankFinder())),
        icon: const DashboardMotionIcon(Icons.local_hospital_outlined), label: Text(text(_EmergencyText.facilities))),
      const SizedBox(height:12),
      Text(text(_EmergencyText.limits)),
    ])),
  );
}
