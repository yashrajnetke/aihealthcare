import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';
import 'document_profile_parser.dart';

const maxDocumentBytes = 15 * 1024 * 1024;
const maxDocumentPages = 3;
const maxProfileImagePixels = 24000000;

/// Check encoded image dimensions without allocating a full decoded bitmap.
Future<void> validateProfileImage(File file) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(file.path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width <= 0 || descriptor.height <= 0 || descriptor.width * descriptor.height > maxProfileImagePixels) {
        throw const FormatException('Image resolution too large.');
      }
    } finally { descriptor.dispose(); }
  } finally { buffer.dispose(); }
}

Future<DocumentProfileFields?> pickProfileDocument() async {
  TextRecognizer? recognizer;
  Directory? temporary;
  PdfDocument? pdf;
  try {
    final selected = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      allowMultiple: false, withData: false,
    );
    if (selected == null) return null;
    final picked = selected.files.single;
    final path = picked.path;
    if (path == null || picked.size <= 0 || picked.size > maxDocumentBytes) {
      throw const FormatException('Select a JPG, PNG or PDF up to 15 MB.');
    }
    final file = File(path);
    final actualSize = await file.length();
    if (actualSize <= 0 || actualSize > maxDocumentBytes) throw const FormatException('File too large.');
    final extension = picked.extension?.toLowerCase();
    recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final text = StringBuffer();
    if (extension == 'pdf') {
      temporary = await Directory.systemTemp.createTemp('profile-scan-');
      pdf = await PdfDocument.openFile(path);
      if (pdf.pagesCount < 1 || pdf.pagesCount > maxDocumentPages) {
        throw const FormatException('Select a PDF containing one to three pages.');
      }
      for (var i = 1; i <= pdf.pagesCount; i++) {
        final page = await pdf.getPage(i);
        try {
          if (!page.width.isFinite || !page.height.isFinite || page.width <= 0 || page.height <= 0) throw const FormatException('Invalid PDF dimensions.');
          final factor = math.min(2.5, 2000 / math.max(page.width, page.height));
          final image = await page.render(width: page.width * factor,
            height: page.height * factor, format: PdfPageImageFormat.png);
          if (image == null) throw const FormatException('PDF page could not be read.');
          final rendered = File('${temporary.path}/page-$i.png');
          try {
            await rendered.writeAsBytes(image.bytes, flush: true);
            final result = await recognizer.processImage(InputImage.fromFilePath(rendered.path));
            text.writeln(result.text);
          } finally {
            if (await rendered.exists()) await rendered.delete();
          }
        } finally {
          await page.close();
        }
      }
    } else if (['jpg', 'jpeg', 'png'].contains(extension)) {
      await validateProfileImage(file);
      final result = await recognizer.processImage(InputImage.fromFilePath(path));
      text.writeln(result.text);
    } else {
      throw const FormatException('Unsupported document format.');
    }
    return extractDocumentProfile(text.toString());
  } finally {
    try { await pdf?.close(); } catch (_) {}
    try { await recognizer?.close(); } catch (_) {}
    try { await temporary?.delete(recursive: true); } catch (_) {}
    // Clear only the picker-managed temporary cache, not the original document.
    try { await FilePicker.platform.clearTemporaryFiles(); } catch (_) {}
  }
}

class DocumentProfileReview extends StatefulWidget {
  const DocumentProfileReview({super.key, required this.fields});
  final DocumentProfileFields fields;
  @override State<DocumentProfileReview> createState() => _DocumentProfileReviewState();
}

class _DocumentProfileReviewState extends State<DocumentProfileReview> {
  late final name = TextEditingController(text: widget.fields.name ?? '');
  late final city = TextEditingController(text: widget.fields.city ?? '');
  @override void dispose() { name.dispose(); city.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) => AlertDialog(
    title: const Text('Review extracted details'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Check every field against your document. Recognition can be wrong. Only reviewed name and city will fill the profile; your document is not proof of identity.'),
      const SizedBox(height: 12),
      TextField(controller: name, maxLength: 100,
        decoration: const InputDecoration(labelText: 'Full name')),
      TextField(controller: city, maxLength: 100,
        decoration: const InputDecoration(labelText: 'City')),
      const Text('Leave any uncertain field blank. Existing profile values are not overwritten.'),
    ])),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: () {
        Navigator.pop(context, DocumentProfileFields(
          name: name.text.trim().isEmpty ? null : name.text.trim(),
          city: city.text.trim().isEmpty ? null : city.text.trim(),
        ));
      }, child: const Text('Apply to profile')),
    ],
  );
}
