import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';

class HealthChat extends StatefulWidget {
  const HealthChat({super.key});
  @override State<HealthChat> createState() => _HealthChatState();
}
class _HealthChatState extends State<HealthChat> {
  final question = TextEditingController();
  bool consent = false, busy = false, includePrevious = false;
  String error = '';
  String language = 'en';
  String mode = 'general';
  static const modes = <String, String>{
    'app_guide': 'Help using AI Health Care',
    'general': 'General health education',
    'symptoms': 'Understand symptoms',
    'report_terms': 'Understand medical report terms',
    'prevention': 'Preventive health',
    'specialty': 'Understand doctor specialties',
  };
  final messages = <({String question, String answer})>[];
  @override void dispose() { question.dispose(); super.dispose(); }

  Future<void> send() async {
    if (busy || !consent) return;
    final value = question.text.trim();
    if (value.length < 3 || value.length > 1500) {
      setState(() => error = 'Enter a question between 3 and 1500 characters.');
      return;
    }
    setState(() { busy = true; error = ''; consent = false; });
    try {
      final call = FirebaseFunctions.instanceFor(region: 'us-central1').httpsCallable(
        'healthEducationV1', options: HttpsCallableOptions(timeout: const Duration(seconds: 50)));
      final previous=includePrevious&&messages.isNotEmpty?messages.last:null;
      final result = await call.call<dynamic>({if(previous!=null)...{'includePrevious':true,'previous':{'question':previous.question,'answer':previous.answer}},'question': value, 'consent': true, 'language': language, 'mode': mode});
      final data = result.data;
      if (data is! Map || data['answer'] is! String || (data['answer'] as String).trim().isEmpty) {
        throw StateError('Invalid answer');
      }
      if (!mounted) return;
      setState(() {
        messages.add((question: value, answer: data['answer'] as String));
        if (messages.length > 10) messages.removeAt(0);
        question.clear(); includePrevious=false;
        consent = false;
      });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) setState(() => error = switch (e.code) {
        'permission-denied' || 'unauthenticated' => 'Sign in and verify your email first.',
        'resource-exhausted' => 'Usage limit reached. Try later.',
        _ => 'AI service unavailable. No answer was generated.',
      });
    } catch (_) {
      if (mounted) setState(() => error = 'AI service unavailable. No answer was generated.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('AI Health Assistant', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('General education only. AI may make mistakes. For urgent symptoms or blood needs contact emergency services or your treating hospital. Do not rely on this chat for diagnosis or treatment.'),
      for (final message in messages) ...[
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Text(message.question))),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: SelectableText(message.answer))),
      ],
      if (messages.isNotEmpty) TextButton(onPressed: busy ? null : () => setState((){messages.clear();includePrevious=false;consent=false;}), child: const Text('Clear conversation')),
      DropdownButtonFormField<String>(
        initialValue: language,
        decoration: const InputDecoration(labelText: 'AI reply language'),
        items: const [
          DropdownMenuItem(value: 'en', child: Text('English')),
          DropdownMenuItem(value: 'mr', child: Text('मराठी')),
          DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
        ],
        onChanged: busy ? null : (value) {
          if (value != null) setState(() { language = value; consent = false; });
        },
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: mode,
        decoration: const InputDecoration(labelText: 'Education topic'),
        items: modes.entries.map((entry) =>
          DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
        onChanged: busy ? null : (value) {
          if (value != null) setState(() { mode = value; consent = false; });
        },
      ),
      if (mode == 'report_terms')
        const Text('Type a medical term or a non-identifying question about a measurement. Do not paste a full medical report or patient details.'),
      if (mode == 'symptoms')
        const Text('Not a diagnostic or triage service. If symptoms are severe or urgent, seek medical care immediately.'),
      const SizedBox(height: 12),
      TextField(controller: question, enabled: !busy, maxLength: 1500, minLines: 2, maxLines: 5,
        onChanged: (_) { if (consent) setState(() => consent = false); },
        decoration: const InputDecoration(labelText: 'Ask a general question')),
      if(messages.isNotEmpty&&messages.last.answer.length<=4000)CheckboxListTile(value:includePrevious,
        title:const Text('Include my previous question and answer for this follow-up'),
        onChanged:busy?null:(v)=>setState((){includePrevious=v==true;consent=false;})),
      CheckboxListTile(value: consent, onChanged: busy ? null : (v) => setState(() => consent = v ?? false),
        title: const Text('Send this question to Google Gemini through the app server. Do not include names, contact information or personal medical records.')),
      FilledButton(onPressed: busy || !consent ? null : send, child: const Text('Send question')),
      if (busy) const LinearProgressIndicator(),
      if (error.isNotEmpty) Text(error),
    ]);
}
