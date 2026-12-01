import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import '../theme/tokens.dart';
import 'picture.dart';
import 'tap.dart';

export 'package:latlong2/latlong.dart' show LatLng;

/// Build 20 (piece G, design/new-look/live): the map of Last seen and live location, drawn from
/// OpenStreetMap's map (no paid map) with its credit in the corner, and the pin of a person: the initials
/// kept, the ring saying the state, always with its word (LivePins).

/// What a pin's ring says (LivePins).
enum ArkaPinLook {
  /// Live and moving: filled green, a halo and an arrow the way he is going.
  liveMoving,

  /// Live and not moving: filled green, a small halo.
  liveStill,

  /// The trail's last position: white with a green ring.
  lastSeen,

  /// Nothing for 20 minutes: white with a red ring and a dashed halo.
  silent,

  /// After check-out: gray.
  afterCheckOut,

  /// A position Android marked as made up: an amber ring, a dashed halo and a mark.
  fakeGps,
}

/// One person on the map.
class ArkaMapPin {
  const ArkaMapPin({required this.point, required this.initials, required this.look, this.label, this.heading, this.accuracyM, this.onTap});

  final LatLng point;
  final String initials;
  final ArkaPinLook look;

  /// The words over the pin: "Aryan · 4 s", "Gaurav · Silent".
  final String? label;

  /// Degrees from north, for the arrow of a moving pin.
  final double? heading;

  /// The accuracy circle, in metres (a live pin).
  final double? accuracyM;
  final VoidCallback? onTap;
}

/// A numbered stop of the day.
class ArkaMapStop {
  const ArkaMapStop({required this.point, required this.number});

  final LatLng point;
  final int number;
}

const Color _red = Color(0xFFD93025);
const Color _amber = Color(0xFFC77700);
const Color _gray = Color(0xFF6F7B74);
const Color _shadowInk = Color(0x4714201A); // rgba(20,32,26,.28)

/// The circle of initials with its ring, [size] across (38 on the map, 40 on the pin board).
class ArkaPinBadge extends StatelessWidget {
  const ArkaPinBadge({super.key, required this.initials, required this.look, this.size = 38, this.flat = false});

  final String initials;
  final ArkaPinLook look;
  final double size;

  /// No shadow: the badge as the leading of a row, not over a map.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final (fill, border, ink) = switch (look) {
      ArkaPinLook.liveMoving || ArkaPinLook.liveStill => (ArkaColors.tint, Colors.white, Colors.white),
      ArkaPinLook.lastSeen => (Colors.white, ArkaColors.tint, ArkaColors.ok),
      ArkaPinLook.silent => (Colors.white, _red, ArkaColors.wait),
      ArkaPinLook.afterCheckOut => (_gray, Colors.white, Colors.white),
      ArkaPinLook.fakeGps => (Colors.white, _amber, ArkaColors.wait),
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 2.5),
        boxShadow: flat ? null : const [BoxShadow(color: _shadowInk, blurRadius: 5, offset: Offset(0, 1.5))],
      ),
      child: Text(
        initials,
        maxLines: 1,
        style: TextStyle(fontFamily: 'Inter', fontSize: size >= 44 ? 14 : 13, height: 1, fontWeight: FontWeight.w700, color: ink),
      ),
    );
  }
}

/// The halo around a pin: live (solid, green), silent (dashed, red), fake GPS (dashed, amber).
class _Halo extends StatelessWidget {
  const _Halo({required this.look});

  final ArkaPinLook look;

  @override
  Widget build(BuildContext context) {
    final (size, color, dashed) = switch (look) {
      ArkaPinLook.liveMoving => (56.0, ArkaColors.tint, false),
      ArkaPinLook.liveStill => (44.0, ArkaColors.tint, false),
      ArkaPinLook.silent => (60.0, _red, true),
      ArkaPinLook.fakeGps => (48.0, _amber, true),
      _ => (0.0, Colors.transparent, false),
    };
    if (size == 0) return const SizedBox.shrink();
    return CustomPaint(size: Size.square(size), painter: _HaloPainter(color: color, dashed: dashed));
  }
}

class _HaloPainter extends CustomPainter {
  const _HaloPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 0.75;
    canvas.drawCircle(c, r, Paint()..color = color.withValues(alpha: 0.13));
    final line = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (!dashed) {
      canvas.drawCircle(c, r, line);
      return;
    }
    const dash = 4.0, gap = 3.0;
    final steps = (2 * math.pi * r / (dash + gap)).floor();
    for (var i = 0; i < steps; i++) {
      final a = i * 2 * math.pi / steps;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, dash / r, false, line);
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.color != color || old.dashed != dashed;
}

/// A pin as the map draws it: the halo, the arrow, the badge, the fake GPS mark, and the label over it. The pin's
/// centre is the centre of the [size] box.
class ArkaPin extends StatelessWidget {
  const ArkaPin({super.key, required this.initials, required this.look, this.label, this.heading, this.badge = 38, this.size = 140});

  final String initials;
  final ArkaPinLook look;
  final String? label;
  final double? heading;
  final double badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    final half = size / 2;
    final silentLabel = look == ArkaPinLook.silent;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        _Halo(look: look),
        if (look == ArkaPinLook.liveMoving && heading != null)
          Transform.rotate(
            angle: heading! * math.pi / 180,
            child: Transform.translate(offset: const Offset(0, -27), child: CustomPaint(size: const Size(12, 9), painter: _ArrowPainter())),
          ),
        ArkaPinBadge(initials: initials, look: look, size: badge),
        if (look == ArkaPinLook.fakeGps)
          Positioned(
            left: half + badge / 2 - 8,
            top: half - badge / 2 - 6,
            child: Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: _amber,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x4D14201A), blurRadius: 3, offset: Offset(0, 1))],
              ),
              child: const Text('!', style: TextStyle(fontFamily: 'Inter', fontSize: 12, height: 1, fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        if (label != null)
          Positioned(
            bottom: half + badge / 2 + 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(9),
                boxShadow: const [BoxShadow(color: Color(0x3814201A), blurRadius: 4, offset: Offset(0, 1))],
              ),
              child: Text(
                label!,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  height: 16 / 11.5,
                  fontWeight: FontWeight.w600,
                  color: silentLabel ? ArkaColors.late : ArkaColors.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = ArkaColors.tint);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}

/// The Live tag in the map's corner.
class ArkaLiveTag extends StatelessWidget {
  const ArkaLiveTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x3314201A), blurRadius: 4, offset: Offset(0, 1))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF2E8B4E),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Color(0x382E8B4E), spreadRadius: 3)],
          ),
        ),
        const SizedBox(width: 6),
        const Text('Live', style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, height: 1, fontWeight: FontWeight.w600, color: ArkaColors.ok)),
      ]),
    );
  }
}

/// The map: OpenStreetMap's map with the day's dotted trail, the live tail, the numbered stops, the office and
/// the pins, the Live tag when [live], and the credit. The camera fits everything shown (or [fit]).
class ArkaMap extends StatelessWidget {
  const ArkaMap({
    super.key,
    this.pins = const [],
    this.trail = const [],
    this.tail = const [],
    this.stops = const [],
    this.trailDots = true,
    this.office,
    this.live = false,
    this.fit,
    this.pan = true,
    this.maxZoom = 16,
    this.fitKey,
  });

  final List<ArkaMapPin> pins;

  /// The day's 10-minute positions, drawn dotted (the road between two of them is not known).
  final List<LatLng> trail;

  /// The live positions since the map opened, drawn solid.
  final List<LatLng> tail;
  final List<ArkaMapStop> stops;

  /// A small open circle at each trail position.
  final bool trailDots;

  /// Where the office is (Settings, Office pin).
  final LatLng? office;
  final bool live;

  /// What the camera fits; everything shown when null.
  final List<LatLng>? fit;

  /// Drag and pinch (the full map); otherwise pinch and double tap only, so a page around it scrolls.
  final bool pan;
  final double maxZoom;

  /// What the map shows (a person and a day): when it changes, the camera fits again. The camera also fits again
  /// when something first arrives (the data comes after the map), never as positions move, so a pan or a zoom
  /// stays while the pins move.
  final String? fitKey;

  /// OpenStreetMap's map is drawn from the network; tests and screenshots draw a plain sketch instead.
  static bool tiles = kIsWeb || Platform.environment['FLUTTER_TEST'] != 'true';

  /// Agra, when there is nothing to show yet.
  static const LatLng agra = LatLng(27.1767, 78.0081);

  static const String _credit = 'https://www.openstreetmap.org/copyright';

  @override
  Widget build(BuildContext context) {
    final all = fit ??
        [
          for (final p in pins) p.point,
          ...trail,
          ...tail,
          for (final s in stops) s.point,
          if (office != null) office!,
        ];
    final camera = [fitKey ?? '', fit == null ? 'all' : 'fit', pins.isEmpty, trail.isEmpty, stops.isEmpty, office == null].join('|');
    final options = MapOptions(
      initialCenter: all.isEmpty ? agra : all.first,
      initialZoom: all.isEmpty ? 12 : 15,
      initialCameraFit: all.length < 2 ? null : CameraFit.coordinates(coordinates: all, padding: const EdgeInsets.fromLTRB(56, 72, 56, 48), maxZoom: maxZoom),
      minZoom: 4,
      maxZoom: 19,
      backgroundColor: const Color(0xFFECEEE8),
      interactionOptions: InteractionOptions(
        flags: pan ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom | InteractiveFlag.scrollWheelZoom,
      ),
    );
    final circles = [
      for (final p in pins)
        if (p.accuracyM != null && p.accuracyM! > 0 && (p.look == ArkaPinLook.liveMoving || p.look == ArkaPinLook.liveStill))
          CircleMarker(
            point: p.point,
            radius: p.accuracyM!,
            useRadiusInMeter: true,
            color: ArkaColors.tint.withValues(alpha: 0.12),
            borderColor: ArkaColors.tint.withValues(alpha: 0.4),
            borderStrokeWidth: 1.2,
          ),
    ];
    return Stack(children: [
      Positioned.fill(
        child: FlutterMap(key: ValueKey(camera), options: options, children: [
          if (tiles)
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'in.stgreenenergy.arka', maxNativeZoom: 19)
          else
            const _Sketch(),
          if (trail.length > 1)
            PolylineLayer(polylines: [
              Polyline(points: trail, strokeWidth: 3, color: ArkaColors.tint.withValues(alpha: 0.75), pattern: const StrokePattern.dotted(spacingFactor: 2.2)),
            ]),
          if (tail.length > 1) PolylineLayer(polylines: [Polyline(points: tail, strokeWidth: 4, color: ArkaColors.tint)]),
          if (circles.isNotEmpty) CircleLayer(circles: circles),
          MarkerLayer(markers: [
            if (trailDots)
              for (final t in trail)
                Marker(
                  point: t,
                  width: 10,
                  height: 10,
                  child: Container(
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: ArkaColors.tint, width: 2.2)),
                  ),
                ),
            if (office != null)
              Marker(
                point: office!,
                width: 72,
                height: 64,
                child: const Column(mainAxisSize: MainAxisSize.min, children: [
                  ArkaPicture('house', size: 34),
                  Text('Office', style: TextStyle(fontFamily: 'Inter', fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
                ]),
              ),
            for (final s in stops)
              Marker(
                point: s.point,
                width: 22,
                height: 22,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ArkaColors.ink,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x4D14201A), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                  child: Text('${s.number}',
                      style: const TextStyle(fontFamily: 'Inter', fontSize: 11, height: 1, fontWeight: FontWeight.w700, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
                ),
              ),
            for (final p in pins)
              Marker(
                point: p.point,
                width: 140,
                height: 140,
                child: ArkaTap(
                  onTap: p.onTap,
                  child: ArkaPin(initials: p.initials, look: p.look, label: p.label, heading: p.heading),
                ),
              ),
          ]),
        ]),
      ),
      if (live) const Positioned(left: 12, top: 12, child: ArkaLiveTag()),
      Positioned(
        right: 6,
        bottom: 6,
        child: ArkaTap(
          onTap: () => launchUrl(Uri.parse(_credit), mode: LaunchMode.externalApplication),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(4)),
            child: const Text('© OpenStreetMap', style: TextStyle(fontFamily: 'Inter', fontSize: 10, height: 1.4, color: ArkaColors.ink2)),
          ),
        ),
      ),
    ]);
  }
}

/// The plain sketch of streets drawn under the pins in tests and screenshots (the boards' stand-in map).
class _Sketch extends StatelessWidget {
  const _Sketch();

  @override
  Widget build(BuildContext context) => const SizedBox.expand(child: CustomPaint(painter: _SketchPainter()));
}

class _SketchPainter extends CustomPainter {
  const _SketchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFECEEE8));
    final street = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 38) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height * 0.18, 0), street);
    }
    for (var y = 0.0; y < size.height + size.width * 0.1; y += 42) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - size.width * 0.1), street);
    }
    final road = Paint()
      ..color = const Color(0xFFF7E9C4)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-10, size.height * 0.34), Offset(size.width + 10, size.height * 0.62), road);
    final main = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * 0.62, -10), Offset(size.width * 0.68, size.height + 10), main);
    canvas.drawLine(Offset(-10, size.height * 0.82), Offset(size.width + 10, size.height * 0.7), main);
  }

  @override
  bool shouldRepaint(_SketchPainter old) => false;
}
