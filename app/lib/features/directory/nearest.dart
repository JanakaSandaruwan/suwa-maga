import 'dart:async';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';

/// A point on the map, in decimal degrees.
typedef Here = ({double lat, double lng});

/// Where the phone is, so that "where to go" can put the nearest place first
/// (#215). Janaka, 9 Dec 2026: "Yes, add it", to "Do you want "Where to go"
/// sorted by the phone's location?".
///
/// The position is held in memory and nowhere else: no store keeps it, and no
/// request carries it, to Gemini or to anyone (P4, X1). Nothing waits for it:
/// a list shows at once in the directory's order and is sorted again when a
/// position comes. The app asks for location only when the patient taps
/// [NearestButton]; with permission given before, it reads the position at
/// start without asking.
class Nearest {
  Nearest._();

  /// Set by `main.dart` only, so tests and every build without it ask for
  /// nothing and keep the directory's order.
  static Nearest? instance;

  /// Makes [instance] and, if the phone already allows it, reads the
  /// position. Never throws.
  static void start() {
    final nearest = instance = Nearest._();
    unawaited(nearest._withoutAsking());
  }

  /// The phone's last position, or null.
  final position = ValueNotifier<Here?>(null);

  /// True while a tap on [NearestButton] waits for a position.
  final finding = ValueNotifier<bool>(false);

  /// True once a tap found no position: permission refused, location off,
  /// or no fix in time.
  final failed = ValueNotifier<bool>(false);

  Future<void> _withoutAsking() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        await _read();
      }
    } on Object {
      // No position: the order stays the directory's.
    }
  }

  /// The patient asked for the nearest place first: ask for permission if
  /// the phone has not given it, then read the position.
  Future<void> ask() async {
    if (finding.value) return;
    finding.value = true;
    failed.value = false;
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        await _read();
      }
    } on Object {
      // Handled below: no position.
    } finally {
      finding.value = false;
      if (position.value == null) failed.value = true;
    }
  }

  Future<void> _read() async {
    final now = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    position.value = (lat: now.latitude, lng: now.longitude);
  }
}

/// [places] with the ones nearest [here] first, by straight-line distance.
/// Places with no coordinates follow, in the order they came; with no [here]
/// the order is unchanged. Two places as far away keep their order.
List<Facility> nearestFirst(List<Facility> places, Here? here) {
  if (here == null) return places;
  final located = [
    for (final (i, f) in places.indexed)
      if (kmFrom(here, f) case final km?) (i: i, km: km, f: f),
  ]..sort((a, b) => a.km != b.km ? a.km.compareTo(b.km) : a.i - b.i);
  return [
    for (final p in located) p.f,
    for (final f in places)
      if (f.lat == null || f.lng == null) f,
  ];
}

/// How far [place] is from [here], in kilometres, as the crow flies; null if
/// either is unknown.
double? kmFrom(Here? here, Facility place) {
  final lat = place.lat;
  final lng = place.lng;
  if (here == null || lat == null || lng == null) return null;
  const earthKm = 6371.0;
  double rad(double degrees) => degrees * math.pi / 180;
  final dLat = rad(lat - here.lat);
  final dLng = rad(lng - here.lng);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(here.lat)) *
          math.cos(rad(lat)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * earthKm * math.asin(math.min(1, math.sqrt(a)));
}

/// "About 12 km from you", or "Less than 1 km from you".
String distanceText(AppLocalizations l10n, double km) => km < 1
    ? l10n.outcome_distance_near
    : l10n.outcome_distance_km(km.round().toString());

/// Builds with [places] nearest first once the phone's position is known
/// ([Nearest]), and in their own order before that or without [Nearest].
class NearestPlaces extends StatelessWidget {
  const NearestPlaces({super.key, required this.places, required this.builder});

  final List<Facility> places;
  final Widget Function(BuildContext context, List<Facility> places, Here? here)
  builder;

  @override
  Widget build(BuildContext context) {
    final nearest = Nearest.instance;
    if (nearest == null) return builder(context, places, null);
    return ValueListenableBuilder<Here?>(
      valueListenable: nearest.position,
      builder: (context, here, _) =>
          builder(context, nearestFirst(places, here), here),
    );
  }
}

/// "Show the nearest first": asks for the phone's position ([Nearest.ask]).
/// Shown only while there is no position, and never with no [Nearest].
class NearestButton extends StatelessWidget {
  const NearestButton({super.key});

  @override
  Widget build(BuildContext context) {
    final nearest = Nearest.instance;
    if (nearest == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: Listenable.merge([
        nearest.position,
        nearest.finding,
        nearest.failed,
      ]),
      builder: (context, _) {
        if (nearest.position.value != null) {
          return Text(l10n.outcome_nearest_note, style: text.bodySmall);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: nearest.finding.value ? null : nearest.ask,
                icon: const Icon(Icons.my_location_outlined),
                label: Text(
                  nearest.finding.value
                      ? l10n.outcome_nearest_finding
                      : l10n.outcome_nearest_button,
                ),
              ),
            ),
            if (nearest.failed.value)
              Text(l10n.outcome_nearest_failed, style: text.bodySmall),
          ],
        );
      },
    );
  }
}
