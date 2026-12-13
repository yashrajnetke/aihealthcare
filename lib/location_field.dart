import 'package:flutter/material.dart';
import 'dashboard_motion_icon.dart';
import 'package:country_state_city/country_state_city.dart' as geo;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

List<String> matchPlaceNames(Iterable<String> names, String query) {
  final term = query.trim().toLowerCase();
  if (term.isEmpty) return const [];
  final matches = names.where((name) => name.toLowerCase().startsWith(term)).toSet().toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return matches.take(8).toList();
}

class LocationDirectory {
  static Future<List<geo.Country>>? _countries;
  static final _cities = <String, Future<List<geo.City>>>{};
  static Future<List<geo.Country>> countries() async {
    try {
      return await (_countries ??= geo.getAllCountries());
    } catch (_) {
      _countries = null;
      rethrow;
    }
  }
  static Future<List<geo.City>> cities(String code) async {
    try {
      return await _cities.putIfAbsent(code, () => geo.getCountryCities(code));
    } catch (_) {
      _cities.remove(code);
      rethrow;
    }
  }
}

Future<List<String>> loadCityNames(String code) async =>
    (await LocationDirectory.cities(code)).map((c) => c.name).toSet().toList();

class LocationField extends StatefulWidget {
  const LocationField({super.key, required this.controller, required this.label,
    this.enabled = true, this.maxLength = 100, this.validator, this.onChanged,
    this.onSubmitted, this.errorText, this.allowCountry = false,
    this.cityLoader = loadCityNames, this.premium = false, this.showLocationNotice = true});
  final Future<List<String>> Function(String) cityLoader;
  final TextEditingController controller;
  final String label;
  final bool enabled;
  final int maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged, onSubmitted;
  final String? errorText;
  // Country-wide queries are only appropriate for general Maps discovery.
  final bool allowCountry;
  final bool premium, showLocationNotice;
  @override
  LocationFieldState createState() => LocationFieldState();
}

class LocationFieldState extends State<LocationField> {
  final focus = FocusNode();
  String countryCode = 'IN', countryName = 'India';
  List<String> cities = [], suggestions = [];
  bool locating = false, loading = false, choosingCountry = false;
  String? status;
  int generation = 0;
  int _cityLoadGeneration = 0;

  @override
  void initState() {
    super.initState();
    focus.addListener(focusChanged);
  }

  void focusChanged() {
    if (!mounted || !widget.enabled) return;
    if (focus.hasFocus) {
      if (cities.isEmpty && !loading) loadCities();
      else updateSuggestions();
    } else {
      setState(() => suggestions = []);
    }
  }

  @override
  void dispose() {
    generation++;
    focus.removeListener(focusChanged);
    focus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LocationField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cityLoader != oldWidget.cityLoader || !widget.enabled) {
      _cityLoadGeneration++;
      loading = false;
      suggestions = [];
      if (widget.cityLoader != oldWidget.cityLoader) cities = [];
    }
    if (!widget.enabled && oldWidget.enabled) {
      generation++;
      locating = false;
      status = null;
    }
  }

  Future<void> loadCities() async {
    if (!mounted || !widget.enabled) return;
    final code = countryCode;
    final request = ++_cityLoadGeneration;
    bool isCurrent() => mounted && widget.enabled &&
        request == _cityLoadGeneration && countryCode == code;
    setState(() { loading = true; status = null; });
    try {
      final data = await widget.cityLoader(code).timeout(const Duration(seconds: 10));
      if (!isCurrent()) return;
      setState(() {
        cities = data;
        loading = false;
      });
      updateSuggestions();
    } catch (_) {
      if (isCurrent()) setState(() {
        loading = false;
        status = 'City suggestions unavailable. You can type manually.';
      });
    }
  }

  void updateSuggestions() {
    if (!mounted) return;
    setState(() => suggestions = focus.hasFocus
      ? matchPlaceNames(cities, widget.controller.text) : []);
  }

  void select(String value) {
    if (!widget.enabled || value.isEmpty || value.length > widget.maxLength) return;
    widget.controller.value = TextEditingValue(text: value,
      selection: TextSelection.collapsed(offset: value.length));
    widget.onChanged?.call(value);
    focus.unfocus();
    setState(() { suggestions = []; status = null; });
  }

  Future<void> chooseCountry() async {
    if (!widget.enabled || locating || choosingCountry) return;
    focus.unfocus();
    setState(() => choosingCountry = true);
    try {
      final countries = await LocationDirectory.countries().timeout(const Duration(seconds: 10));
      if (!mounted || !widget.enabled) return;
      final selected = await showDialog<geo.Country>(context: context,
        useRootNavigator: false, builder: (_) => _CountryPicker(countries: countries));
      if (selected == null || !mounted || !widget.enabled) return;
      setState(() {
        countryCode = selected.isoCode;
        countryName = selected.name;
        cities = [];
        suggestions = [];
      });
      if (widget.allowCountry) select(countryName);
      await loadCities();
    } catch (_) {
      if (mounted && widget.enabled) setState(() => status = 'Country list unavailable. Enter the location manually.');
    } finally {
      if (mounted) setState(() => choosingCountry = false);
    }
  }

  Future<void> useCurrentLocation() async {
    if (!widget.enabled || locating || choosingCountry) return;
    focus.unfocus();
    final request = ++generation;
    final original = widget.controller.text;
    setState(() { locating = true; status = null; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Turn on device location services, then retry.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
        throw StateError('Location permission was not granted. You can type manually or enable it in Android settings.');
      }
      final position = await Geolocator.getCurrentPosition(locationSettings:
        const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
      final places = await placemarkFromCoordinates(position.latitude, position.longitude)
        .timeout(const Duration(seconds: 15));
      if (!mounted || !widget.enabled || request != generation ||
          widget.controller.text != original) return;
      if (places.isEmpty) throw StateError('Could not resolve a city. Enter it manually.');
      final place = places.first;
      final city = (place.locality ?? '').trim();
      if (city.isEmpty || city.length > widget.maxLength) {
        throw StateError('Could not resolve a city. Enter it manually.');
      }
      // Do not persist coordinates, street address or a location stream.
      final code = (place.isoCountryCode ?? '').trim();
      if (code.isNotEmpty && code != countryCode) {
        setState(() {
          _cityLoadGeneration++;
          loading = false;
          countryCode = code;
          countryName = place.country ?? code;
          cities = [];
          suggestions = [];
        });
      }
      select(city);
      if (mounted) setState(() => status = 'City filled from current location. Review before saving.');
    } on StateError catch (error) {
      if (mounted && request == generation) setState(() => status = error.message.toString());
    } catch (_) {
      if (mounted && request == generation) setState(() => status = 'Location lookup failed. Enter the city manually.');
    } finally {
      if (mounted && request == generation) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(controller: widget.controller, focusNode: focus,
        enabled: widget.enabled && !locating && !choosingCountry, maxLength: widget.maxLength,
        textCapitalization: TextCapitalization.words, validator: widget.validator,
        textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.search,
        onFieldSubmitted: widget.onSubmitted,
        style: widget.premium ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16) : null,
        decoration: InputDecoration(labelText: widget.label, errorText: widget.errorText,
          prefixIcon: widget.premium ? const DashboardMotionIcon(Icons.location_on_outlined) : null),
        onChanged: (value) { widget.onChanged?.call(value); updateSuggestions(); }),
      if (widget.enabled && suggestions.isNotEmpty)
        Material(elevation: 2, child: Column(children: [
          for (final value in suggestions)
            ListTile(dense: true, title: Text(value), onTap: () => select(value)),
        ])),
      if (widget.premium) ...[
        OutlinedButton(
          onPressed: widget.enabled && !locating && !choosingCountry ? chooseCountry : null,
          child: Row(children: [
            const DashboardMotionIcon(Icons.public, size: 21),
            const SizedBox(width: 10),
            Expanded(child: Text('Country: $countryName')),
            const Icon(Icons.chevron_right),
          ])),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: widget.enabled && !locating && !choosingCountry ? useCurrentLocation : null,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const DashboardMotionIcon(Icons.my_location, size: 21),
            const SizedBox(width: 10),
            Flexible(child: Text(locating ? 'Finding your city…' : 'Use current location',
              textAlign: TextAlign.center)),
          ])),
      ] else Wrap(spacing: 8, children: [
        TextButton.icon(onPressed: widget.enabled && !locating && !choosingCountry ? chooseCountry : null,
          icon: const Icon(Icons.public), label: Text('Country: $countryName')),
        TextButton.icon(onPressed: widget.enabled && !locating && !choosingCountry ? useCurrentLocation : null,
          icon: const Icon(Icons.my_location), label: const Text('Use current location')),
      ]),
      if (loading && focus.hasFocus && widget.enabled) const Text('Loading city suggestions…'),
      if (locating || choosingCountry) const LinearProgressIndicator(),
      if (status != null) Semantics(liveRegion: true, child: Text(status!)),
      if (widget.showLocationNotice) const Text('Location is optional; device geocoding may use an online service. Only the selected city is filled.'),
    ]);
}

class _CountryPicker extends StatefulWidget {
  const _CountryPicker({required this.countries});
  final List<geo.Country> countries;
  @override State<_CountryPicker> createState() => _CountryPickerState();
}
class _CountryPickerState extends State<_CountryPicker> {
  String query = '';
  @override Widget build(BuildContext context) {
    final matches = widget.countries.where((c) =>
      c.name.toLowerCase().startsWith(query.trim().toLowerCase())).toList()
      ..sort((a,b) => a.name.compareTo(b.name));
    return AlertDialog(title: const Text('Select country'),
      content: SizedBox(width: 360, height: 360, child: Column(children: [
        TextField(decoration: const InputDecoration(labelText: 'Search country'),
          onChanged: (value) => setState(() => query = value)),
        Expanded(child: ListView.builder(itemCount: matches.length, itemBuilder: (context, index) {
          final item = matches[index];
          return ListTile(title: Text(item.name), onTap: () => Navigator.pop(context, item));
        })),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))]);
  }
}
