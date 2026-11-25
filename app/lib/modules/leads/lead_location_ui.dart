import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../location/location_models.dart' show metersBetween;
import 'lead_actions.dart' show refreshAfterAction;
import 'lead_location.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

/// The text Ask on WhatsApp sends when Settings has no saved message for it (crm.whatsapp.location_ask).
const locationAskText =
    'Namaste {name}, this is {staff} from {company}. Please send the location of the house where the solar goes: in WhatsApp tap the pin, then Location, then Send your current location, while you are at home.';

/// How far a pin is from the office, in km; null without both.
double? pinKmFromOffice(double? lat, double? lng, CrmSettings s) =>
    lat == null || lng == null || s.officeLat == null || s.officeLng == null ? null : metersBetween(s.officeLat!, s.officeLng!, lat, lng) / 1000;

/// "6.2 km from the office" (or "Location set" without the office pin).
String kmWords(double? km) => km == null ? 'Location set' : '${km < 10 ? km.toStringAsFixed(1) : km.round()} km from the office';

/// Where the pin came from, in words: "From the customer, by Anjali, 25 Nov · confirmed at the site".
String pinFromWords(LeadRow lead, {required String? setByName}) {
  final from = switch (lead.pinSource) {
    'pasted' => 'From the customer',
    'shared' => 'Shared from the customer\'s message',
    'typed' => 'Typed in',
    'site' => 'Set at the site',
    _ => 'Pin set',
  };
  final when = lead.pinSetAt == null ? null : OfficeTime.date(OfficeTime.dayOf(OfficeTime.wall(lead.pinSetAt!)));
  return [
    [from, if (setByName != null && lead.pinSource != 'site') 'by $setByName', if (when != null) when].join(', '),
    if (lead.pinConfirmedAt != null && lead.pinSource != 'site') 'confirmed at the site',
  ].join(' · ');
}

/// Reads what was copied or shared and, when it holds a place, shows the check before saving it on the
/// lead (Build 16, F3). [source]: pasted or shared.
Future<void> setLocationFrom(BuildContext context, WidgetRef ref, LeadRow lead, String text, {String source = 'pasted'}) async {
  final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
  final repo = ref.read(leadsRepositoryProvider);
  var found = readLocation(text, refLat: settings.officeLat, refLng: settings.officeLng);
  if (found is FoundShortLink) {
    try {
      final pin = await repo.pinOfShortLink(found.url);
      found = pin == null ? const FoundNothing() : FoundPin(pin.lat, pin.lng);
    } catch (_) {
      if (context.mounted) leadToast(context, 'The link did not open. Check the network, or open it in Maps and share it to Arka.');
      return;
    }
  }
  if (!context.mounted) return;
  switch (found) {
    case FoundLive():
      leadToast(context, 'This is a live location. Ask for the current location.');
      return;
    case FoundNothing() || FoundShortLink():
      leadToast(context, 'Arka could not find a location in this.');
      return;
    case FoundPin(:final lat, :final lng):
      await showLeadSheet<void>(context, builder: (_) => LocationCheckSheet(lead: lead, lat: lat, lng: lng, text: text, source: source));
  }
}

/// The check before saving: how far from the office, a warning when far, refused outside India.
class LocationCheckSheet extends ConsumerStatefulWidget {
  const LocationCheckSheet({super.key, required this.lead, required this.lat, required this.lng, required this.text, this.source = 'pasted'});

  final LeadRow lead;
  final double lat;
  final double lng;
  final String text;
  final String source;

  @override
  ConsumerState<LocationCheckSheet> createState() => _LocationCheckSheetState();
}

class _LocationCheckSheetState extends ConsumerState<LocationCheckSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _save({bool replace = false}) async {
    if (_busy) return;
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.leadSetLocation(widget.lead.id, widget.lat, widget.lng, source: widget.source, text: widget.text, replace: replace);
      refreshAfterAction(container, widget.lead.id);
      navigator.pop();
      messenger?.showSnackBar(SnackBar(content: Text('Location saved on ${widget.lead.firstName}.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final km = pinKmFromOffice(widget.lat, widget.lng, settings);
    final india = inIndia(widget.lat, widget.lng);
    final far = km != null && km > settings.farKm;
    final confirmed = widget.lead.pinConfirmedAt != null;
    return LeadSheetBody(children: [
      LeadSheetTitle(
        title: india ? 'Location found' : 'Outside India',
        line: india ? '${kmWords(km)}. Set it as ${widget.lead.name}\'s location?' : 'This place is outside India. Check what was sent.',
      ),
      if (far && india) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: 'This is ${km.round()} km from the office. Check what was sent.'),
      if (confirmed && india)
        const ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.blue, text: 'The pin was confirmed at the site. Saving replaces it; the timeline keeps the old one.'),
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : (confirmed ? 'Replace the pin' : 'Save the location'), block: true, onPressed: !india || _busy ? null : () => _save(replace: confirmed)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: ArkaButton('See on the map', kind: ArkaButtonKind.white, block: true, onPressed: () => openMaps(lat: widget.lat, lng: widget.lng, see: true)),
      ),
    ]);
  }
}

/// Build 16 (F3, solution section 16): the Location line under the Address. Empty: "No location yet" with
/// Paste location and Ask on WhatsApp. Filled: how far from the office and where it came from, with Open in
/// Maps, Copy and Change.
/// The Location line in a group that follows the lead as it is saved: in the first call form's Home block
/// (solution, section 16), where the sheet holds a copy of the lead from when it opened.
class LeadLocationLine extends ConsumerWidget {
  const LeadLocationLine({super.key, required this.lead});

  final LeadRow lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fresh = ref.watch(leadPageProvider(lead.id)).valueOrNull?.lead ?? lead;
    return ArkaGroup(inset: ArkaInset.none, children: [LocationCell(lead: fresh, canWork: true, stacked: true)]);
  }
}

class LocationCell extends ConsumerWidget {
  const LocationCell({super.key, required this.lead, required this.canWork, this.setByName, this.stacked = false});

  final LeadRow lead;
  final bool canWork;
  final String? setByName;

  /// The buttons under the words, for a narrow column (the first call form on the tablet).
  final bool stacked;

  Future<void> _paste(BuildContext context, WidgetRef ref) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!context.mounted) return;
    if (text.trim().isEmpty) {
      leadToast(context, 'Nothing copied yet. In WhatsApp, open the location and copy its link or plus code.');
      return;
    }
    await setLocationFrom(context, ref, lead, text);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final has = lead.lat != null && lead.lng != null;
    // the words, and the buttons beside them, or under them in a narrow column
    Widget cell({required String title, TextStyle? titleStyle, required String line, required List<Widget> buttons}) => ArkaCell(
          dense: true,
          leading: const ArkaTile(icon: ArkaIcons.place),
          title: title,
          titleStyle: titleStyle,
          subtitle: stacked ? null : line,
          subtitleWidget: !stacked
              ? null
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(line, style: ArkaType.sub),
                  if (buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, runSpacing: 6, children: buttons)),
                ]),
          trailing: stacked || buttons.isEmpty ? null : Row(mainAxisSize: MainAxisSize.min, children: buttons),
        );
    if (!has) {
      return cell(
        title: 'No location yet',
        titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.cust),
        line: 'Paste what the customer sent on WhatsApp: the location link or its plus code',
        buttons: [
          if (canWork) ArkaButton('Ask', kind: ArkaButtonKind.plain, onPressed: () => askLocationOnWhatsApp(context, lead)),
          if (canWork) ArkaButton('Paste location', kind: ArkaButtonKind.tint, small: true, onPressed: () => _paste(context, ref)),
        ],
      );
    }
    final km = pinKmFromOffice(lead.lat, lead.lng, settings);
    return cell(
      title: kmWords(km),
      line: pinFromWords(lead, setByName: setByName),
      buttons: [
        if (canWork) ArkaButton('Change', kind: ArkaButtonKind.plain, onPressed: () => _paste(context, ref)),
        ArkaButton('Open in Maps', kind: ArkaButtonKind.tint, small: true, onPressed: () async {
          final ok = await openMaps(lat: lead.lat, lng: lead.lng);
          if (!ok && context.mounted) leadToast(context, 'Maps did not open on this device.');
        }),
      ],
    );
  }
}

/// Ask on WhatsApp: the customer's chat with the saved message that asks for the location of the house.
/// Nothing is sent until the person taps Send in WhatsApp.
Future<void> askLocationOnWhatsApp(BuildContext context, LeadRow lead) async {
  final phone = lead.mainPhone;
  if (phone == null) {
    leadToast(context, 'This lead has no number yet.');
    return;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final settings = container.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
  final staff = container.read(meProvider).valueOrNull?.name;
  final text = fillTemplate(settings.whatsapp['location_ask'] ?? locationAskText, {'name': lead.name, 'staff': staff, 'company': settings.companyName});
  final opened = await openWhatsApp(phone, text: text);
  if (!opened && context.mounted) await showTextToCopy(context, title: 'WhatsApp ${lead.firstName}', text: text, phone: phone);
}

/// At a booking with no location yet, asked once (solution, section 16, decision 1).
Future<void> askLocationAtBooking(BuildContext context, LeadRow lead) async {
  final ask = await showLeadSheet<bool>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      const LeadSheetTitle(title: 'No location yet. Ask on WhatsApp?', line: 'The customer sends the location of the house. It gives the visit its Leave by and the route.'),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: ArkaButton('Ask on WhatsApp', icon: ArkaIcons.whatsapp, block: true, onPressed: () => Navigator.pop(sheet, true))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false))),
    ]),
  );
  if (ask == true && context.mounted) await askLocationOnWhatsApp(context, lead);
}

/// The last lead whose page was open, for Share to Arka ("Set as Ritu Agrawal's location?").
final lastLeadOpenProvider = StateProvider<LeadRow?>((ref) => null);

/// What another app shared to Arka (Android's Share list): filed on the lead opened last, after the check;
/// with no lead opened yet, Arka asks which lead (solution, section 16).
Future<void> onSharedText(BuildContext context, WidgetRef ref, String text) async {
  var lead = ref.read(lastLeadOpenProvider);
  if (lead == null) {
    var open = const <LeadRow>[];
    try {
      open = await ref.read(leadsRepositoryProvider).list('open');
    } catch (_) {
      // offline: nothing to pick from
    }
    if (!context.mounted) return;
    if (open.isEmpty) {
      leadToast(context, 'No open lead to put this location on.');
      return;
    }
    lead = await pickLeadForLocation(context, open);
    if (lead == null || !context.mounted) return;
  }
  await setLocationFrom(context, ref, lead, text, source: 'shared');
}

/// The leads to choose from, as the picker shows them: the ones without a pin first, then by name; [query]
/// matches a part of the name, the phone or the area.
List<LeadRow> leadsForLocation(List<LeadRow> leads, String query) {
  final q = query.trim().toLowerCase();
  final digits = q.replaceAll(RegExp(r'[^0-9]'), '');
  bool hit(LeadRow l) =>
      q.isEmpty ||
      l.name.toLowerCase().contains(q) ||
      (l.area ?? '').toLowerCase().contains(q) ||
      (digits.length >= 3 && (l.mainPhone ?? '').replaceAll(RegExp(r'[^0-9]'), '').contains(digits));
  final list = [for (final l in leads) if (hit(l)) l];
  list.sort((a, b) {
    final pa = a.lat == null ? 0 : 1, pb = b.lat == null ? 0 : 1;
    return pa != pb ? pa - pb : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return list;
}

/// "Whose location is this?": a sheet with a search box and the open leads, the ones with no location first.
Future<LeadRow?> pickLeadForLocation(BuildContext context, List<LeadRow> leads) => showLeadSheet<LeadRow>(
      context,
      builder: (sheet) => _LeadPicker(leads: leads),
    );

class _LeadPicker extends StatefulWidget {
  const _LeadPicker({required this.leads});

  final List<LeadRow> leads;

  @override
  State<_LeadPicker> createState() => _LeadPickerState();
}

class _LeadPickerState extends State<_LeadPicker> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = leadsForLocation(widget.leads, _query.text);
    return LeadSheetBody(children: [
      const LeadSheetTitle(title: 'Whose location is this?', line: 'Pick the lead; the location is checked before it is saved.'),
      const ArkaGap(10),
      ArkaSearchField(controller: _query, hint: 'Name, phone or area', onChanged: (_) => setState(() {})),
      const ArkaGap(8),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: shown.isEmpty
            ? Padding(padding: const EdgeInsets.all(20), child: Text('No lead matches.', style: ArkaType.sub))
            : ListView(shrinkWrap: true, children: [
                ArkaGroup(children: [
                  for (final l in shown.take(40))
                    ArkaCell(
                      dense: true,
                      title: l.name,
                      subtitle: [if ((l.area ?? '').trim().isNotEmpty) l.area!.trim(), l.lat == null ? 'No location yet' : 'Has a location'].join(' · '),
                      onTap: () => Navigator.of(context).pop(l),
                    ),
                ]),
              ]),
      ),
    ]);
  }
}
