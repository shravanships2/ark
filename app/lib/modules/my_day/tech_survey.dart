import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import '../leads/visit_moves.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_time.dart';

/// The guided form's fields (solution, section 8), by group: key, words, a number or text.
const techSurveyGroups = <(String, List<(String, String, bool)>)>[
  ('The roof', [('roof_type', 'Roof type (RCC, tin, other)', false), ('roof_length_ft', 'Length, ft', true), ('roof_width_ft', 'Width, ft', true), ('direction', 'Facing', false), ('building_height_ft', 'Building height, ft', true), ('parapet_height_ft', 'Parapet, ft', true)]),
  ('Shade and the structure', [('shade', 'Shade and objects on the roof', false), ('structure_needed', 'Structure needed', false), ('fits_kw', 'The size that fits, kW', true)]),
  ('Places and the cable', [('inverter_spot', 'Inverter place', false), ('board_spot', 'Boards place', false), ('cable_route', 'Cable route', false), ('cable_length_m', 'Cable length, m', true), ('earthing', 'Earthing place', false)]),
  ('Meter and access', [('phase', 'Phase (single, three)', false), ('sanctioned_kw', 'Sanctioned load, kW', true), ('meter_distance_m', 'Meter distance, m', true), ('stairs', 'Stairs', false), ('lifting_path', 'Lifting path', false)]),
];

/// Build 16 (Step 2 D): the technical survey's steps for its technician, as the site visit has them: Start
/// the trip (the route opens with it), I have reached (checked against the site's pin).
class TechSurveySteps extends ConsumerStatefulWidget {
  const TechSurveySteps({super.key, required this.check, this.lat, this.lng, required this.onChanged});

  final SiteCheck check;
  final double? lat;
  final double? lng;
  final VoidCallback onChanged;

  @override
  ConsumerState<TechSurveySteps> createState() => _TechSurveyStepsState();
}

class _TechSurveyStepsState extends ConsumerState<TechSurveySteps> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function((double, double)? here) action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final here = await VisitMoves.here();
      await action(here);
      widget.onChanged();
    } catch (e) {
      if (mounted) setState(() => _error = 'It did not save. Check the network and the location, then try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.check;
    final repo = ref.read(myDayRepositoryProvider);
    final String line;
    final Widget? button;
    if (c.reachedAt != null) {
      line = 'Reached ${OfficeTime.clock(c.reachedAt!)}${c.reachedDistanceM == null ? ', the site\'s pin is set from here' : ', ${c.reachedDistanceM} m from the pin'}. Fill the form, then the result.';
      button = null;
    } else if (c.leftAt != null) {
      line = 'On the way since ${OfficeTime.clock(c.leftAt!)}.';
      button = ArkaButton(_busy ? 'Saving' : 'I have reached', icon: ArkaIcons.place, onPressed: _busy ? null : () => _run((h) => repo.siteCheckReach(c.id, lat: h?.$1, lng: h?.$2)));
    } else {
      line = 'Start the trip when you leave; the route opens with it.';
      button = ArkaButton(_busy ? 'Saving' : 'Start the trip', icon: ArkaIcons.directions, onPressed: _busy ? null : () => _run((h) async {
            await repo.siteCheckLeave(c.id, lat: h?.$1, lng: h?.$2);
            if (widget.lat != null && widget.lng != null) await openMaps(lat: widget.lat, lng: widget.lng);
          }));
    }
    return ArkaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ArkaEyebrow('Technical survey · the visit'),
        const SizedBox(height: 8),
        Text(line, style: ArkaType.body.copyWith(fontSize: 15)),
        if (button != null) ...[const SizedBox(height: 12), button],
        // Open in Maps, the route to the site's pin (solution, section 16)
        if (widget.lat != null && widget.lng != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ArkaButton('Open in Maps', kind: ArkaButtonKind.gray, small: true, icon: ArkaIcons.directions, onPressed: () => openMaps(lat: widget.lat, lng: widget.lng)),
          ),
        ],
        if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!, margin: const EdgeInsets.only(top: 10)),
      ]),
    );
  }
}

/// Build 16 (Step 2 D): the guided form: what the technician found, saved on the survey as he goes.
class TechSurveyForm extends ConsumerStatefulWidget {
  const TechSurveyForm({super.key, required this.check, required this.onChanged});

  final SiteCheck check;
  final VoidCallback onChanged;

  @override
  ConsumerState<TechSurveyForm> createState() => _TechSurveyFormState();
}

class _TechSurveyFormState extends ConsumerState<TechSurveyForm> {
  late final Map<String, TextEditingController> _fields = {
    for (final g in techSurveyGroups)
      for (final f in g.$2) f.$1: TextEditingController(text: widget.check.form[f.$1] == null ? '' : '${widget.check.form[f.$1]}'),
  };
  late final _notes = TextEditingController(text: '${widget.check.form['notes'] ?? ''}');
  bool _busy = false;
  String? _said;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final numbers = {for (final g in techSurveyGroups) for (final f in g.$2) if (f.$3) f.$1};
    final form = <String, dynamic>{
      for (final e in _fields.entries)
        if (e.value.text.trim().isNotEmpty) e.key: numbers.contains(e.key) ? (num.tryParse(e.value.text.trim()) ?? e.value.text.trim()) : e.value.text.trim(),
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
    };
    setState(() {
      _busy = true;
      _said = null;
    });
    try {
      await ref.read(myDayRepositoryProvider).siteCheckSurvey(widget.check.id, form);
      widget.onChanged();
      if (mounted) setState(() => _said = 'The form is saved on the survey.');
    } catch (e) {
      if (mounted) setState(() => _said = 'The form did not save. Check the numbers, then try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final g in techSurveyGroups) ...[
        ArkaLabel(g.$1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: [
            for (final f in g.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ArkaTextArea(hint: f.$2, controller: _fields[f.$1], lines: 1),
              ),
          ]),
        ),
      ],
      const ArkaLabel('Notes for the executive'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'Anything the quote needs to know', controller: _notes, lines: 2)),
      if (_said != null) ArkaCaption(_said!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save the form', kind: ArkaButtonKind.tint, block: true, onPressed: _busy ? null : _save),
      ),
    ]);
  }
}
