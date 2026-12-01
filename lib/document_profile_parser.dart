// Only extract explicitly labelled profile fields; do not infer medical
// information or persist document numbers, raw OCR text, or images.
class DocumentProfileFields {
  const DocumentProfileFields({this.name, this.city});
  final String? name, city;
  bool get isEmpty => name == null && city == null;
}

String? _validField(String value) {
  final text = value.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (text.length < 2 || text.length > 100 ||
      RegExp(r'[0-9@:/\\]').hasMatch(text) ||
      !RegExp(r'[A-Za-z]').hasMatch(text)) return null;
  if (RegExp(r'\b(aadhaar|aadhar|passport|government|date of birth|address|mobile|phone|email|blood group|signature|pin code|identity card|father|mother|guardian|hospital|patient id)\b', caseSensitive: false).hasMatch(text)) return null;
  // OCR can omit a value. Another bare field label is not personal data.
  if (RegExp(r'^(?:full name|name of holder|holder name|name|city|town|state|district|country|gender|sex|nationality|occupation|date|dob|age|id|uid|number|surname|first name|last name|given name)$',
      caseSensitive: false).hasMatch(text)) return null;
  return text;
}

DocumentProfileFields extractDocumentProfile(String text) {
  final names = <String>{};
  final cities = <String>{};
  final lines = text.split(RegExp(r'[\r\n]+')).map((line) => line.trim()).toList();
  final namePattern = RegExp(r'^(?:full name|name of holder|holder name|name)\s*(?::|-)?\s*$', caseSensitive: false);
  final cityPattern = RegExp(r'^(?:city|town|city/town|town/city)\s*(?::|-)?\s*$', caseSensitive: false);
  final inlineName = RegExp(r'^(?:full name|name of holder|holder name|name)\s*[:\-]\s*(.+)$', caseSensitive: false);
  final inlineCity = RegExp(r'^(?:city|town|city/town|town/city)\s*[:\-]\s*(.+)$', caseSensitive: false);
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    String? value;
    Set<String>? destination;
    final n = inlineName.firstMatch(line);
    final c = inlineCity.firstMatch(line);
    if (n != null) {
      value = n.group(1); destination = names;
    } else if (c != null) {
      value = c.group(1); destination = cities;
    } else if (i + 1 < lines.length && namePattern.hasMatch(line)) {
      value = lines[i + 1]; destination = names;
    } else if (i + 1 < lines.length && cityPattern.hasMatch(line)) {
      value = lines[i + 1]; destination = cities;
    }
    final cleaned = value == null ? null : _validField(value);
    if (cleaned != null && destination != null) destination.add(cleaned);
  }
  return DocumentProfileFields(
    name: names.length == 1 ? names.single : null,
    city: cities.length == 1 ? cities.single : null,
  );
}
