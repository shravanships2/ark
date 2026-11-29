import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// The pictures in the glossy 3D finish of the ST Green logo (design/new-look/art3d, approved 25 Nov 2026,
/// request R34). Every icon in Arka draws one of them, from the PNG copies in assets/art3d. Arrows, ticks,
/// the three dots, the glyph on a filled button, chips and tags stay line icons, because a picture cannot do
/// their job. WhatsApp draws the icon Bharat gave on 25 Nov (assets/brand/whatsapp.png), as it is.
///
/// A screen still names an icon by meaning (`ArkaIcons.call`); the design system's icon places (tiles,
/// quick actions, buttons that are not filled, the tab bar, the sidebar, notes, the search fields, icon
/// buttons) draw the picture of that icon through [ArkaGlyph]. A glyph with no picture stays a line icon.
// a runtime map: IconData overrides ==, so it cannot key a const map
final Map<IconData, String> _pictures = {
  LucideIcons.home: 'house',
  LucideIcons.listChecks: 'tasks',
  LucideIcons.users: 'people',
  LucideIcons.sun: 'roof',
  LucideIcons.folder: 'folder',
  LucideIcons.layoutGrid: 'grid',
  LucideIcons.calendar: 'calendar',
  LucideIcons.calendarCheck: 'calendar',
  LucideIcons.calendarPlus: 'calendar',
  LucideIcons.fileText: 'quote',
  LucideIcons.alertTriangle: 'note',
  LucideIcons.indianRupee: 'coin',
  LucideIcons.landmark: 'bank',
  LucideIcons.zap: 'bolt',
  LucideIcons.battery: 'bolt',
  LucideIcons.scanLine: 'scan',
  LucideIcons.spline: 'chart',
  LucideIcons.camera: 'camera',
  LucideIcons.phone: 'phone',
  LucideIcons.phoneIncoming: 'phone',
  LucideIcons.phoneMissed: 'missed',
  LucideIcons.slidersHorizontal: 'filter',
  LucideIcons.messageCircle: 'whatsapp',
  LucideIcons.messageSquare: 'chat',
  LucideIcons.messageSquarePlus: 'chat',
  LucideIcons.stickyNote: 'pencil',
  LucideIcons.pencil: 'pencil',
  LucideIcons.navigation: 'navigate',
  LucideIcons.image: 'image',
  LucideIcons.search: 'search',
  LucideIcons.fileSpreadsheet: 'download',
  LucideIcons.downloadCloud: 'download',
  LucideIcons.plus: 'plus',
  LucideIcons.clock: 'clock',
  LucideIcons.history: 'clock',
  LucideIcons.info: 'help',
  LucideIcons.helpCircle: 'help',
  LucideIcons.logOut: 'logout',
  LucideIcons.key: 'shield',
  LucideIcons.lock: 'shield',
  LucideIcons.badgeCheck: 'shield',
  LucideIcons.shieldCheck: 'shield',
  LucideIcons.bell: 'bell',
  LucideIcons.bellRing: 'bell',
  LucideIcons.mapPin: 'pin',
  LucideIcons.locateFixed: 'pin',
  LucideIcons.user: 'user',
  LucideIcons.userPlus: 'user',
  LucideIcons.userCheck: 'user',
  LucideIcons.maximize2: 'swap',
  LucideIcons.wifiOff: 'offline',
  LucideIcons.refreshCw: 'update',
  LucideIcons.truck: 'box',
  LucideIcons.packageCheck: 'box',
  LucideIcons.hammer: 'helmet',
  LucideIcons.wrench: 'gear',
  LucideIcons.doorOpen: 'door',
  LucideIcons.clipboardCheck: 'clipboard',
  LucideIcons.globe: 'globe',
  LucideIcons.trophy: 'trophy',
  LucideIcons.flag: 'target',
  LucideIcons.flame: 'flame',
  LucideIcons.archive: 'archive',
};

/// The picture an icon draws, or null when it stays a line icon.
String? arkaPictureFor(IconData? icon) => icon == null ? null : _pictures[icon];

/// How a picture is drawn: in colour, quiet (an unselected tab: gray at 72%) or disabled (gray and faint, as
/// a disabled button's words).
enum ArkaPictureLook { normal, quiet, disabled }

const _gray = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0,
]);

/// One picture of the set by its name ('phone', 'calendar', 'whatsapp'...), [size] square.
class ArkaPicture extends StatelessWidget {
  const ArkaPicture(this.name, {super.key, this.size = 24, this.look = ArkaPictureLook.normal, this.semanticLabel});

  final String name;
  final double size;
  final ArkaPictureLook look;

  /// For screen readers; without one the picture is left out, as the words next to it say it.
  final String? semanticLabel;

  static String pathOf(String name) => name == 'whatsapp' ? 'assets/brand/whatsapp.png' : 'assets/art3d/$name.png';

  @override
  Widget build(BuildContext context) {
    Widget picture = Image.asset(
      pathOf(name),
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => SizedBox(width: size, height: size),
    );
    if (look != ArkaPictureLook.normal) {
      picture = Opacity(opacity: look == ArkaPictureLook.quiet ? 0.72 : 0.4, child: ColorFiltered(colorFilter: _gray, child: picture));
    }
    return picture;
  }
}

/// Turns the pictures off below it: the Jobs screens keep their line icons while Jobs are on hold (24 Nov).
class ArkaLineIcons extends InheritedWidget {
  const ArkaLineIcons({super.key, required super.child, this.on = true});

  final bool on;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ArkaLineIcons>()?.on ?? false;

  @override
  bool updateShouldNotify(ArkaLineIcons oldWidget) => oldWidget.on != on;
}

/// The icon at an icon place: the picture when [icon] has one (and pictures are on here), drawn
/// [pictureSize] square (a third larger than the line icon, as each picture carries its own shadow);
/// otherwise the line icon at [size] in [color].
class ArkaGlyph extends StatelessWidget {
  const ArkaGlyph(this.icon, {super.key, required this.size, required this.color, this.pictureSize, this.look = ArkaPictureLook.normal});

  final IconData icon;
  final double size;
  final Color color;
  final double? pictureSize;
  final ArkaPictureLook look;

  @override
  Widget build(BuildContext context) {
    final name = ArkaLineIcons.of(context) ? null : arkaPictureFor(icon);
    if (name == null) return Icon(icon, size: size, color: color);
    return ArkaPicture(name, size: pictureSize ?? (size * 1.35).roundToDouble(), look: look);
  }
}
