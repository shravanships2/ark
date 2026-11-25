import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../theme/tokens.dart';

/// The icons the design draws, by what they mean in Arka. The boards use Lucide; this is the one place
/// that names them, so a screen says `ArkaIcons.call` and never picks an icon of its own. Material
/// icons are used only where Lucide (0.257) has no equivalent.
class ArkaIcons {
  ArkaIcons._();

  // the phone tabs and the sidebar
  static const IconData home = LucideIcons.home;
  static const IconData myDay = LucideIcons.listChecks;
  static const IconData leads = LucideIcons.users;
  static const IconData jobs = LucideIcons.sun;
  static const IconData more = LucideIcons.layoutGrid;
  static const IconData visits = LucideIcons.calendar;
  static const IconData quotes = LucideIcons.fileText;
  static const IconData attention = LucideIcons.alertTriangle;
  // Build 16: a Hot lead (the rating's flame); a closed lead (D3)
  static const IconData hot = LucideIcons.flame;
  static const IconData archive = LucideIcons.archive;
  static const IconData money = LucideIcons.indianRupee;
  static const IconData bank = LucideIcons.landmark;
  static const IconData discom = LucideIcons.zap;
  static const IconData serials = LucideIcons.scanLine;
  static const IconData salesTeam = LucideIcons.spline;
  static const IconData attendance = LucideIcons.camera;
  static const IconData calls = LucideIcons.phone;
  static const IconData settings = LucideIcons.slidersHorizontal;
  static const IconData people = LucideIcons.users;

  // actions
  static const IconData call = LucideIcons.phone;
  static const IconData whatsapp = LucideIcons.messageCircle;
  static const IconData directions = LucideIcons.navigation;
  static const IconData camera = LucideIcons.camera;
  static const IconData gallery = LucideIcons.image;
  static const IconData note = LucideIcons.fileText;
  static const IconData addNote = LucideIcons.pencil;
  static const IconData search = LucideIcons.search;
  static const IconData exportExcel = LucideIcons.fileSpreadsheet;
  static const IconData list = LucideIcons.list;
  static const IconData board = LucideIcons.columns;
  static const IconData add = LucideIcons.plus;
  static const IconData close = LucideIcons.x;
  static const IconData menu = LucideIcons.moreHorizontal;
  static const IconData back = LucideIcons.chevronLeft;
  static const IconData chevron = LucideIcons.chevronRight;
  static const IconData chevronDown = LucideIcons.chevronDown;
  static const IconData check = LucideIcons.check;
  static const IconData clock = LucideIcons.clock;
  static const IconData info = LucideIcons.info;
  static const IconData warning = LucideIcons.alertTriangle;
  static const IconData logOut = LucideIcons.logOut;
  static const IconData password = LucideIcons.key;
  static const IconData lock = LucideIcons.lock;
  static const IconData bell = LucideIcons.bell;
  static const IconData sounds = LucideIcons.zap;
  static const IconData place = LucideIcons.mapPin;
  static const IconData help = LucideIcons.helpCircle;
  static const IconData addPerson = LucideIcons.userPlus;
  static const IconData person = LucideIcons.user;
  static const IconData team = LucideIcons.users;
  static const IconData calendarCheck = LucideIcons.calendarCheck;
  static const IconData handOver = LucideIcons.maximize2;
  static const IconData document = LucideIcons.fileText;
  static const IconData badgeCheck = LucideIcons.badgeCheck;
  static const IconData offline = LucideIcons.wifiOff;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData send = LucideIcons.send;
  static const IconData edit = LucideIcons.pencil;
  static const IconData later = LucideIcons.clock;
  static const IconData problem = LucideIcons.alertTriangle;
  static const IconData rupee = LucideIcons.indianRupee;
  static const IconData truck = LucideIcons.truck;
  static const IconData build = LucideIcons.hammer;

  /// A door: the office, an office visit.
  static const IconData office = LucideIcons.doorOpen;

  /// The phone's battery (battery saving off for Arka).
  static const IconData battery = LucideIcons.battery;

  /// A ringing bell: a notification that rings, the phone state.
  static const IconData bellRing = LucideIcons.bellRing;

  // the 9 job stages, one icon each (stage 5, Installation, is a solar panel drawn by ArkaPanelIcon)
  static const IconData booking = LucideIcons.clipboardCheck;
  static const IconData registration = LucideIcons.globe;
  static const IconData discomApproval = LucideIcons.shieldCheck;
  static const IconData payment = LucideIcons.indianRupee;
  static const IconData netMeter = LucideIcons.gauge;
  static const IconData solarOn = LucideIcons.sun;
  static const IconData subsidy = LucideIcons.landmark;
  static const IconData service = LucideIcons.wrench;
}

/// The icon of one of the 9 job stages (1 to 9), at [size]: Lucide where it has one, the solar panel
/// for Installation. The colour comes from the nearest IconTheme, as with any Icon.
Widget stageIcon(int stage, {double size = 16}) {
  final data = switch (stage) {
    1 => ArkaIcons.booking,
    2 => ArkaIcons.registration,
    3 => ArkaIcons.discomApproval,
    4 => ArkaIcons.payment,
    6 => ArkaIcons.netMeter,
    7 => ArkaIcons.solarOn,
    8 => ArkaIcons.subsidy,
    9 => ArkaIcons.service,
    _ => null,
  };
  return data == null ? ArkaPanelIcon(size: size) : Icon(data, size: size);
}

/// The names of the 9 stages, as the design writes them.
const List<String> stageNames = [
  'Booking',
  'Registration',
  'DISCOM approval',
  'Payment',
  'Installation',
  'Net meter',
  'Solar ON',
  'Subsidy',
  'Service',
];

/// The solar panel on a stand that the design uses for stage 5, Installation (Lucide has none). Drawn
/// with the same 24-unit grid and 2-unit stroke as the Lucide icons, in the IconTheme's colour.
class ArkaPanelIcon extends StatelessWidget {
  const ArkaPanelIcon({super.key, this.size = 16, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? ArkaColors.ink;
    return CustomPaint(size: Size.square(size), painter: _PanelPainter(c));
  }
}

class _PanelPainter extends CustomPainter {
  const _PanelPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset o(double x, double y) => Offset(x * k, y * k);
    // M4 18h16l-2-10H6z
    final panel = Path()
      ..moveTo(4 * k, 18 * k)
      ..lineTo(20 * k, 18 * k)
      ..lineTo(18 * k, 8 * k)
      ..lineTo(6 * k, 8 * k)
      ..close();
    canvas.drawPath(panel, p);
    canvas.drawLine(o(5, 13), o(19, 13), p); // M5 13h14
    canvas.drawLine(o(10, 8), o(9.4, 18), p); // M10 8l-.6 10
    canvas.drawLine(o(14, 8), o(14.6, 18), p); // M14 8l.6 10
    canvas.drawLine(o(12, 18), o(12, 21), p); // M12 18v3
    canvas.drawLine(o(9, 21), o(15, 21), p); // M9 21h6
  }

  @override
  bool shouldRepaint(_PanelPainter old) => old.color != color;
}

/// The app icon (design/arka-icon.svg): a gold sun rising behind a white panel on ST Green's green,
/// painted so it stays sharp at any size and needs no asset. Used in the sidebar's brand block.
class ArkaAppIcon extends StatelessWidget {
  const ArkaAppIcon({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: const _AppIconPainter());
  }
}

class _AppIconPainter extends CustomPainter {
  const _AppIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 1024;
    final rect = Offset.zero & size;
    final tile = RRect.fromRectAndRadius(rect, Radius.circular(232 * k));
    canvas.save();
    canvas.clipRRect(tile);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF32893A), Color(0xFF1B5E20)],
        ).createShader(rect),
    );
    final rays = Paint()
      ..color = ArkaColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 46 * k
      ..strokeCap = StrokeCap.round;
    Offset o(double x, double y) => Offset(x * k, y * k);
    canvas.drawLine(o(612, 166), o(612, 108), rays);
    canvas.drawLine(o(452, 232), o(414, 190), rays);
    canvas.drawLine(o(772, 232), o(810, 190), rays);
    canvas.drawLine(o(388, 380), o(330, 368), rays);
    canvas.drawLine(o(836, 380), o(894, 368), rays);
    canvas.drawCircle(o(612, 430), 178 * k, Paint()..color = ArkaColors.gold);
    final panel = Path()
      ..moveTo(285 * k, 540 * k)
      ..lineTo(785 * k, 540 * k)
      ..lineTo(895 * k, 840 * k)
      ..lineTo(175 * k, 840 * k)
      ..close();
    canvas.drawPath(panel, Paint()..color = Colors.white);
    final grid = Paint()
      ..color = ArkaColors.tint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20 * k
      ..strokeCap = StrokeCap.butt;
    canvas.drawLine(o(452, 540), o(415, 840), grid);
    canvas.drawLine(o(618, 540), o(655, 840), grid);
    canvas.drawLine(o(225, 690), o(845, 690), grid);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppIconPainter old) => false;
}

/// A small sun with rays, as the Jobs tab draws it, for places that want it as a painted mark
/// rather than a glyph (the log in and not connected screens may use it later).
class ArkaSunMark extends StatelessWidget {
  const ArkaSunMark({super.key, this.size = 24, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _SunPainter(color));
  }
}

class _SunPainter extends CustomPainter {
  const _SunPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round;
    final c = Offset(12 * k, 12 * k);
    canvas.drawCircle(c, 4 * k, p);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final from = c + Offset(math.cos(a), math.sin(a)) * 8 * k;
      final to = c + Offset(math.cos(a), math.sin(a)) * 10 * k;
      canvas.drawLine(from, to, p);
    }
  }

  @override
  bool shouldRepaint(_SunPainter old) => old.color != color;
}
