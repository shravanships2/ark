import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import 'lead_add_widgets.dart';
import 'lead_location.dart';
import 'lead_location_ui.dart' show kmWords, pinKmFromOffice;
import 'leads_models.dart' show CrmSettings;
import 'leads_repository.dart' show crmSettingsProvider, leadsRepositoryProvider;
import 'leads_queue_models.dart';
import 'leads_queue_repository.dart';
import 'leads_queue_widgets.dart';
import 'leads_queue_words.dart';

/// Add a lead (AddLead board; docs/build-14.md, 5.2), in about ten seconds: the number first. At the tenth
/// digit lead_find_by_phone runs, and a number we know shows its lead at the top with what can be done:
/// Open the lead (when the person may), Add this enquiry (an open or Nurture lead, so a household is
/// never counted twice), Reopen (Nurture, Lost or Disqualified, for the telecaller and those who give
/// leads). Then the name, the area and where it came from (Referral asks who referred). Every new lead
/// lands with the telecaller (note 21): someone who cannot open it is told so and stays here.
class AddLeadScreen extends ConsumerStatefulWidget {
  const AddLeadScreen({super.key, this.phone, this.then});

  /// A number to start with (a call from a number Arka does not know); else the route's ?phone=.
  final String? phone;

  /// `quote` when Add a lead was opened by New quote: the saved lead opens on its quote file (request R68).
  final String? then;

  @override
  ConsumerState<AddLeadScreen> createState() => _AddLeadScreenState();
}

/// What the page says once it is done and the person cannot open the lead.
class _Done {
  const _Done(this.strong, this.text);

  final String strong;
  final String text;
}

class _AddLeadScreenState extends ConsumerState<AddLeadScreen> {
  final _number = TextEditingController();
  final _numberFocus = FocusNode();
  final _name = TextEditingController();
  final _area = TextEditingController();

  /// Build 16 (solution, section 16): the site's location pasted from what the customer sent, saved on the
  /// lead once it is made; [_pinNote] says what was wrong with a paste, or warns when it is far.
  ({double lat, double lng, String text})? _pin;
  String? _pinNote;
  bool _reading = false;
  final _referrer = TextEditingController();
  String? _source;
  bool _busy = false;
  bool _readRoute = false;
  String? _error;
  _Done? _done;

  @override
  void initState() {
    super.initState();
    final start = widget.phone;
    if (start != null) _setNumber(start);
    _numberFocus.addListener(_focusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_readRoute || widget.phone != null) return;
    _readRoute = true;
    try {
      final typed = GoRouterState.of(context).uri.queryParameters['phone'];
      if (typed != null && typed.isNotEmpty) _setNumber(typed);
    } catch (_) {
      // not opened through the router
    }
  }

  @override
  void dispose() {
    _numberFocus.removeListener(_focusChanged);
    _numberFocus.dispose();
    for (final c in [_number, _name, _area, _referrer]) {
      c.dispose();
    }
    super.dispose();
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _setNumber(String typed) {
    final d = phoneDigits(typed);
    _number.value = TextEditingValue(text: spacedDigits(d), selection: TextSelection.collapsed(offset: spacedDigits(d).length));
  }

  String get _digits => phoneDigits(_number.text);

  void _changeNumber() {
    setState(() {
      _number.clear();
      _error = null;
    });
    _numberFocus.requestFocus();
  }

  void _reset() {
    setState(() {
      for (final c in [_number, _name, _area, _referrer]) {
        c.clear();
      }
      _source = null;
      _error = null;
      _done = null;
    });
    _numberFocus.requestFocus();
  }

  /// Who a new lead goes to first: the one telecaller, or the telecaller of the lead just made.
  String _telecaller(List<QueueStaff> staff, {String? id}) {
    if (id != null) {
      for (final p in staff) {
        if (p.id == id) return p.name;
      }
    }
    final telecallers = [
      for (final p in staff)
        if (p.active && p.isTelecaller) p.name,
    ];
    return telecallers.length == 1 ? telecallers.first : 'the telecaller';
  }

  Map<String, dynamic> _details() => {
        if (_source == 'referral' && _referrer.text.trim().isNotEmpty) 'referrer_name': _referrer.text.trim(),
      };

  Future<void> _save(QueueRights rights, String? meId, List<QueueStaff> staff) async {
    if (_busy) return;
    final digits = _digits;
    final source = _source;
    if (!isMobile(digits) || source == null || _name.text.trim().isEmpty) return;
    final repo = ref.read(leadsQueueRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final lead = await repo.create(
        name: _name.text.trim(),
        phone: digits,
        area: _area.text.trim().isEmpty ? null : _area.text.trim(),
        source: source,
        details: _details(),
      );
      final pin = _pin;
      if (pin != null) {
        try {
          await ref.read(leadsRepositoryProvider).leadSetLocation(lead.id, pin.lat, pin.lng, source: 'pasted', text: pin.text);
        } catch (_) {
          // the lead is made; its Location line asks again
        }
      }
      if (!mounted) return;
      if (canOpenNewLead(rights: rights, meId: meId, ownerId: lead.ownerId, telecallerId: lead.telecallerId)) {
        context.go(_where(lead.id));
        return;
      }
      setState(() {
        _busy = false;
        // the rule stays (it lands with the telecaller); the words stay quiet about it (note 23)
        _done = const _Done('Lead added.', '');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = LeadsQueueRepository.explain(e);
      });
      if (LeadsQueueRepository.duplicateLeadId(e) != null) ref.invalidate(phoneMatchesProvider(digits));
    }
  }

  /// Paste location: reads what was copied, finds the pin (a short link through the server), refuses a
  /// live location and a place outside India, and warns when it is far from the office.
  Future<void> _pastePin() async {
    if (_reading) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text ?? '').trim();
    if (!mounted) return;
    if (text.isEmpty) {
      setState(() => _pinNote = 'Nothing copied yet. In WhatsApp, open the location and copy its link or plus code.');
      return;
    }
    final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    var found = readLocation(text, refLat: settings.officeLat, refLng: settings.officeLng);
    if (found is FoundShortLink) {
      setState(() => _reading = true);
      try {
        final pin = await ref.read(leadsRepositoryProvider).pinOfShortLink(found.url);
        found = pin == null ? const FoundNothing() : FoundPin(pin.lat, pin.lng);
      } catch (_) {
        if (mounted) setState(() => _pinNote = 'The link did not open. Check the network, or paste the location again later.');
        return;
      } finally {
        if (mounted) setState(() => _reading = false);
      }
    }
    if (!mounted) return;
    setState(() {
      switch (found) {
        case FoundPin(:final lat, :final lng) when inIndia(lat, lng):
          final km = pinKmFromOffice(lat, lng, settings);
          _pin = (lat: lat, lng: lng, text: text);
          _pinNote = km != null && km > settings.farKm ? 'This is ${km.round()} km from the office. Check what was sent.' : null;
        case FoundPin():
          _pinNote = 'This place is outside India. Check what was sent.';
        case FoundLive():
          _pinNote = 'This is a live location. Ask for the current location.';
        case FoundNothing() || FoundShortLink():
          _pinNote = 'Arka could not find a location in this.';
      }
    });
  }

  /// Where a lead opens once it is saved or found: its page, or its quote file for New quote.
  String _where(String id) => widget.then == 'quote' ? '/leads/$id/quotes?new=1' : '/leads/$id';

  Future<void> _choose(DuplicateChoice c, PhoneMatch m, QueueRights rights, List<QueueStaff> staff) async {
    switch (c) {
      case DuplicateChoice.openLead:
        context.go(_where(m.leadId));
      case DuplicateChoice.addEnquiry:
        final choice = await showEnquirySheet(context, match: m, source: _source, referrer: _referrer.text.trim().isEmpty ? null : _referrer.text.trim());
        if (choice == null || !mounted) return;
        await _run(() => ref.read(leadsQueueRepositoryProvider).addEnquiry(m.leadId, source: choice.source, details: choice.details, note: choice.note), () {
          if (m.canOpen) {
            context.go(_where(m.leadId));
            return null;
          }
          final who = m.workerName;
          return _Done('Enquiry added.', who == null ? 'It joins ${m.name}\'s lead.' : 'It joins ${m.name}\'s lead, and $who gets a call back.');
        });
      case DuplicateChoice.reopen:
        final telecaller = _telecaller(staff);
        final reason = await showReopenSheet(context, match: m, telecaller: telecaller);
        if (reason == null || !mounted) return;
        await _run(() => ref.read(leadsQueueRepositoryProvider).reopen(m.leadId, reason: reason, source: _source), () {
          // a reopened lead has no owner: its telecaller and those who see every lead work it
          if (rights.takesNew || rights.seesAll) {
            context.go(_where(m.leadId));
            return null;
          }
          return _Done('Reopened.', '${m.name} goes to $telecaller for a first call.');
        });
    }
  }

  /// Runs a change; then [after] navigates (null) or says what happened.
  Future<void> _run(Future<void> Function() change, _Done? Function() after) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await change();
      if (!mounted) return;
      final done = after();
      setState(() {
        _busy = false;
        if (done != null) _done = done;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = LeadsQueueRepository.explain(e);
      });
    }
  }

  Future<void> _pickSource() async {
    final picked = await showSourcePicker(context, current: _source);
    if (picked == null || !mounted) return;
    setState(() => _source = picked);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final rightsAsync = ref.watch(queueRightsProvider);
    final rights = rightsAsync.valueOrNull ?? const QueueRights({});
    final me = ref.watch(meProvider).valueOrNull;
    final staff = ref.watch(queueStaffProvider).valueOrNull ?? const <QueueStaff>[];
    final digits = _digits;
    final valid = isMobile(digits);
    final lookup = valid ? ref.watch(phoneMatchesProvider(digits)) : null;
    final matches = lookup?.valueOrNull ?? const <PhoneMatch>[];
    final choices = matches.isEmpty ? null : duplicateChoices(matches.first, rights);
    final blocked = choices?.blocksNewLead ?? false;
    final checking = lookup != null && lookup.isLoading && !lookup.hasValue;
    final referral = _source == 'referral';
    final canSave = !_busy &&
        _done == null &&
        rights.canAdd &&
        valid &&
        !blocked &&
        !checking &&
        _name.text.trim().isNotEmpty &&
        _source != null &&
        (!referral || _referrer.text.trim().isNotEmpty);
    final wide = ArkaFrame.isWide(context);
    final back = rights.queueView || !rightsAsync.hasValue ? 'Leads' : 'My leads';

    final pieces = <Widget>[
      if (rightsAsync.hasValue && !rights.canAdd)
        const ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: 'Your role does not add leads. Ask the telecaller to add it.', margin: EdgeInsets.fromLTRB(16, 8, 16, 0)),
      const ArkaLabel('Mobile number'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: NumberField(
          controller: _number,
          focusNode: _numberFocus,
          autofocus: _done == null,
          onChanged: (_) => setState(() => _error = null),
          trailing: matches.isEmpty || _done != null
              ? null
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _changeNumber,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text('Change the number', style: ArkaType.sub.copyWith(fontSize: 15, color: ArkaColors.tint, fontWeight: FontWeight.w500)),
                  ),
                ),
        ),
      ),
      if (digits.length == 10 && !valid)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text('A mobile number starts with 6, 7, 8 or 9.', style: ArkaType.subRed),
        ),
      if (lookup != null && lookup.hasError && !lookup.hasValue)
        ArkaNote(
          icon: ArkaIcons.offline,
          kind: ArkaNoteKind.gold,
          text: 'This number could not be checked: ${LeadsQueueRepository.explain(lookup.error!)} Saving checks it again.',
        ),
      if (_done != null) ...[
        ArkaNote(icon: ArkaIcons.badgeCheck, kind: ArkaNoteKind.mint, strong: _done!.text.isEmpty ? null : _done!.strong, text: _done!.text.isEmpty ? _done!.strong : _done!.text),
        const ArkaGap(14),
        ArkaActions(columns: 2, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          ArkaButton('Add another', kind: ArkaButtonKind.white, block: true, onPressed: _reset),
          ArkaButton('Back to $back', block: true, onPressed: () => context.go('/leads')),
        ]),
      ] else ...[
        if (choices != null) ...[
          DuplicateCard(
            matches: matches,
            choices: choices,
            now: now,
            busy: _busy,
            telecaller: _telecaller(staff),
            onChoice: (c) => _choose(c, matches.first, rights, staff),
            onOpenOther: (o) => context.go('/leads/${o.leadId}'),
          ),
          const ArkaCaption('A second enquiry joins the same lead with its own source, so a household is never counted twice. A lead in Nurture or Lost reopens from here.'),
        ],
        _form(blocked),
        if (_pinNote != null && !blocked) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _pinNote!),
        if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      ],
    ];

    final save = ArkaButton(_busy ? 'Saving' : 'Save the new lead', block: true, onPressed: canSave ? () => _save(rights, me?.id, staff) : null);

    if (wide) {
      return PlainFields(
        child: ArkaWinPage(children: [
          ArkaCrumb(first: back, firstPath: '/leads', name: 'New lead'),
          const ArkaTop(title: 'New lead', sub: 'The number first: a number we know shows its lead, so a household is never counted twice'),
          Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ...pieces,
                if (_done == null) Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), child: save),
              ]),
            ),
          ),
        ]),
      );
    }
    return PlainFields(child: _phonePage(back, pieces, save));
  }

  Widget _phonePage(String back, List<Widget> pieces, Widget save) {
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: ArkaNavBar(
        title: 'New lead',
        back: back,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/leads');
          }
        },
      ),
      body: Column(children: [
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: pieces)),
        if (_done == null) AddFooter(child: save),
      ]),
    );
  }

  /// Name, area and where it came from; faded and still while the number belongs to a lead that takes
  /// this enquiry (as the board draws it).
  Widget _form(bool blocked) {
    const chevron = ArkaChevron();
    final referral = _source == 'referral';
    final fields = blocked
        ? [
            ArkaField(label: 'Name', value: _name.text.trim(), placeholder: 'Customer\'s name', trailing: chevron),
            ArkaField(label: 'Area', value: _area.text.trim(), placeholder: 'Area or colony', trailing: chevron),
            ArkaField(label: 'Came from', value: _source == null ? null : sourceWords(_source!), placeholder: 'Pick the source', trailing: chevron),
          ]
        : [
            ArkaField(
              label: 'Name',
              child: ArkaFieldText(controller: _name, hint: 'Customer\'s name', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
            ),
            ArkaField(
              label: 'Area',
              child: ArkaFieldText(controller: _area, hint: 'Area or colony', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
            ),
            // the site's location, pasted from what the customer sent on WhatsApp (solution, section 16)
            ArkaField(
              label: 'Location',
              value: _pin == null ? null : kmWords(pinKmFromOffice(_pin!.lat, _pin!.lng, ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings())),
              placeholder: _reading ? 'Reading the link' : 'Paste what the customer sent',
              trailing: ArkaButton(
                _pin == null ? 'Paste' : 'Clear',
                kind: ArkaButtonKind.tint,
                small: true,
                onPressed: _reading ? null : (_pin == null ? _pastePin : () => setState(() => _pin = null)),
              ),
              onTap: _reading || _pin != null ? null : _pastePin,
            ),
            ArkaField(
              label: 'Came from',
              value: _source == null ? null : sourceWords(_source!),
              placeholder: 'Pick the source',
              trailing: chevron,
              onTap: _pickSource,
            ),
            if (referral)
              ArkaField(
                label: 'Who referred them',
                child: ArkaFieldText(controller: _referrer, hint: 'Their name, a customer or a neighbour', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
              ),
          ];
    final form = ArkaForm(margin: const EdgeInsets.fromLTRB(16, 14, 16, 0), children: fields);
    if (!blocked) return form;
    return IgnorePointer(child: Opacity(opacity: 0.45, child: form));
  }
}
