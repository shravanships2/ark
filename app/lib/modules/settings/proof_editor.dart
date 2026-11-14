import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'proof_rules.dart';

/// The icon and tile colour of a kind of proof.
(IconData, ArkaTileColor) proofLook(String type) => switch (type) {
      'photo' => (ArkaIcons.camera, ArkaTileColor.green),
      'number' => (ArkaIcons.netMeter, ArkaTileColor.indigo),
      'date' => (ArkaIcons.visits, ArkaTileColor.blue),
      'choice' => (ArkaIcons.list, ArkaTileColor.orange),
      'yesno' => (ArkaIcons.check, ArkaTileColor.teal),
      'checklist' => (ArkaIcons.myDay, ArkaTileColor.purple),
      _ => (ArkaIcons.edit, ArkaTileColor.gray),
    };

/// The Proof section of a step (note 18): what Done needs, in order. A field opens its sheet; hold one and drag
/// it to move it; Add puts a new one at the end. Locked fields (Arka's own rules need them) show a lock and
/// cannot be taken off. [before] is the list as saved, for the locked fields' rules.
class ProofEditor extends StatelessWidget {
  const ProofEditor({super.key, required this.fields, required this.before, required this.onChanged, this.enabled = true});

  final List<ProofField> fields;
  final List<ProofField> before;
  final ValueChanged<List<ProofField>> onChanged;
  final bool enabled;

  Future<void> _edit(BuildContext context, int? index) async {
    final field = index == null ? null : fields[index];
    final result = await showArkaSheet<ProofEdit>(
      context,
      builder: (_) => ProofFieldSheet(
        field: field,
        before: field == null ? null : before.where((b) => b.key == field.key).firstOrNull,
        taken: [for (final f in fields) f.key],
        otherLabels: [for (var i = 0; i < fields.length; i++) if (i != index) fields[i].label.trim().toLowerCase()],
      ),
    );
    if (result == null) return;
    final next = [...fields];
    if (result.removed && index != null) {
      next.removeAt(index);
    } else if (result.field != null) {
      if (index == null) {
        next.add(result.field!);
      } else {
        next[index] = result.field!;
      }
    }
    onChanged(next);
  }

  void _move(int from, int to) {
    final next = [...fields];
    final f = next.removeAt(from);
    next.insert(to > from ? to - 1 : to, f);
    onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    Widget row(int i) {
      final f = fields[i];
      final (icon, color) = proofLook(f.type);
      final cell = ArkaCell(
        leading: ArkaTile(icon: icon, color: color),
        title: f.label.trim().isEmpty ? 'No words yet' : f.label.trim(),
        subtitle: proofLine(f),
        trailing: f.locked ? const Icon(ArkaIcons.lock, size: 16, color: ArkaColors.ink3) : null,
        chevron: enabled,
        onTap: enabled ? () => _edit(context, i) : null,
      );
      return ReorderableDelayedDragStartListener(
        key: ValueKey('proof-${f.key}'),
        index: i,
        enabled: enabled && fields.length > 1,
        child: i == 0
            ? cell
            : Stack(children: [
                cell,
                Positioned(top: 0, left: ArkaInset.icon.left, right: 0, height: 1, child: const ColoredBox(color: ArkaColors.sep)),
              ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ArkaLabel('Proof to finish', action: enabled ? 'Add' : null, onAction: enabled ? () => _edit(context, null) : null),
      if (fields.isEmpty)
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.softGray),
            title: 'Nothing to fill in',
            subtitle: 'Done needs one tap. Add a photo, a number or a date it should ask for.',
            onTap: enabled ? () => _edit(context, null) : null,
          ),
        ])
      else
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
          clipBehavior: Clip.antiAlias,
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: EdgeInsets.zero,
            onReorder: _move,
            proxyDecorator: (child, index, animation) => Material(color: ArkaColors.card, elevation: 6, shadowColor: const Color(0x33000000), child: child),
            children: [for (var i = 0; i < fields.length; i++) row(i)],
          ),
        ),
      ArkaCaption(fields.length > 1
          ? 'Done waits until the required proof is in. Hold a field and drag it to change the order. A lock marks what Arka\'s rules need.'
          : 'Done waits until the required proof is in. Any step can also take extra photos.'),
    ]);
  }
}

/// What the field sheet decided: the field as saved, or taken off.
class ProofEdit {
  const ProofEdit.saved(ProofField this.field) : removed = false;
  const ProofEdit.removed()
      : field = null,
        removed = true;

  final ProofField? field;
  final bool removed;
}

/// One proof field: what to ask for, its kind, whether Done waits for it, and what its kind needs (how many
/// photos, the unit of a number, the check on a text, the options to pick from, the items of a checklist with
/// the document each one stands for). A locked field keeps its kind, stays required and keeps its check and
/// its items; its words can change and it can ask for more photos.
class ProofFieldSheet extends StatefulWidget {
  const ProofFieldSheet({super.key, this.field, this.before, this.taken = const [], this.otherLabels = const []});

  /// Null for a new field.
  final ProofField? field;

  /// The field as saved.
  final ProofField? before;

  /// The keys on the step, so a new field gets its own.
  final List<String> taken;

  /// The other fields' words, lower case, so two never read the same.
  final List<String> otherLabels;

  @override
  State<ProofFieldSheet> createState() => _ProofFieldSheetState();
}

class _ProofFieldSheetState extends State<ProofFieldSheet> {
  late ProofField _f = widget.field ?? const ProofField(key: '', label: '', type: 'photo', min: 1);
  late final _label = TextEditingController(text: _f.label);
  late final _unit = TextEditingController(text: _f.unit ?? '');
  late final _options = TextEditingController(text: (_f.options ?? const <String>[]).join('\n'));
  late final _pattern = TextEditingController(text: checkOf(_f.pattern) == TextCheck.pattern ? (_f.pattern ?? '') : '');
  late final _digits = TextEditingController(text: exactDigits(_f.pattern)?.toString() ?? '');
  late TextCheck _check = checkOf(_f.pattern);
  late List<ChecklistItem> _items = [...?_f.items];
  String? _problem;

  bool get _isNew => widget.field == null;
  bool get _locked => widget.field?.locked ?? false;
  ProofField? get _before => widget.before ?? (_locked ? widget.field : null);

  @override
  void dispose() {
    for (final c in [_label, _unit, _options, _pattern, _digits]) {
      c.dispose();
    }
    super.dispose();
  }

  void _setType(String type) {
    setState(() {
      _f = _f.withType(type);
      _unit.text = '';
      _options.text = '';
      _pattern.text = '';
      _digits.text = '';
      _check = TextCheck.any;
      _items = [];
      _problem = null;
    });
  }

  /// Adds an item (null [index]) or changes or takes off the one at [index].
  Future<void> _editItem(int? index) async {
    final item = index == null ? null : _items[index];
    final result = await showArkaSheet<ChecklistItemEdit>(
      context,
      builder: (_) => ChecklistItemSheet(
        item: item,
        taken: [for (final i in _items) i.key],
        otherLabels: [for (var i = 0; i < _items.length; i++) if (i != index) _items[i].label.trim().toLowerCase()],
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _problem = null;
      if (result.removed && index != null) {
        _items.removeAt(index);
      } else if (result.item != null) {
        if (index == null) {
          _items.add(result.item!);
        } else {
          _items[index] = result.item!;
        }
      }
    });
  }

  void _moveItem(int from, int to) {
    setState(() {
      final i = _items.removeAt(from);
      _items.insert(to > from ? to - 1 : to, i);
    });
  }

  /// The field as the sheet has it now, or null with [_problem] set.
  ProofField? _current() {
    var f = _f.copyWith(label: _label.text.trim());
    switch (f.type) {
      case 'number':
        f = f.copyWith(unit: _unit.text.trim());
      case 'checklist':
        f = f.copyWith(items: [..._items]);
      case 'choice':
        f = f.copyWith(options: optionsFrom(_options.text));
      case 'text':
        final pattern = patternFor(_check, digits: _digits.text, pattern: _pattern.text);
        if (pattern == null) {
          _problem = 'Say how many digits, from 1 to 30.';
          return null;
        }
        f = f.copyWith(pattern: pattern);
    }
    return f;
  }

  void _save() {
    final f = _current();
    if (f == null) {
      setState(() {});
      return;
    }
    final problem = proofFieldProblem(f, before: _before) ??
        (widget.otherLabels.contains(f.label.trim().toLowerCase()) ? 'Another field is called ${f.label.trim()}. Give this one its own words.' : null);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    if (_isNew) {
      final key = proofKeyFor(f.label, widget.taken);
      Navigator.pop(
        context,
        ProofEdit.saved(ProofField(
          key: key,
          label: f.label,
          type: f.type,
          isRequired: f.isRequired,
          min: f.min,
          unit: f.unit,
          options: f.options,
          pattern: f.pattern,
          items: f.items,
        )),
      );
      return;
    }
    Navigator.pop(context, ProofEdit.saved(f));
  }

  /// The items of a checklist, to tick on the job: hold one and drag it to move it; a lock keeps them as
  /// Arka's rules need them.
  Widget _checklist() {
    Widget row(int i) {
      final item = _items[i];
      final cell = ArkaCell(
        leading: ArkaTile(icon: item.documentKind == null ? ArkaIcons.check : ArkaIcons.document, color: item.documentKind == null ? ArkaTileColor.softGray : ArkaTileColor.soft),
        title: item.label.trim().isEmpty ? 'No words yet' : item.label.trim(),
        subtitle: checklistItemLine(item),
        chevron: !_locked,
        onTap: _locked ? null : () => _editItem(i),
      );
      return ReorderableDelayedDragStartListener(
        key: ValueKey('item-${item.key}'),
        index: i,
        enabled: !_locked && _items.length > 1,
        child: i == 0
            ? cell
            : Stack(children: [
                cell,
                Positioned(top: 0, left: ArkaInset.icon.left, right: 0, height: 1, child: const ColoredBox(color: ArkaColors.sep)),
              ]),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ArkaLabel(
        'Items to tick',
        action: _locked ? null : 'Add',
        onAction: _locked ? null : () => _editItem(null),
        trailing: _locked ? const Icon(ArkaIcons.lock, size: 14, color: ArkaColors.ink3) : null,
      ),
      if (_items.isEmpty)
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.softGray),
            title: 'No items yet',
            subtitle: 'Add each paper the file needs, such as the JCR or the agreement.',
            onTap: _locked ? null : () => _editItem(null),
          ),
        ])
      else
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
          clipBehavior: Clip.antiAlias,
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: EdgeInsets.zero,
            onReorder: _moveItem,
            proxyDecorator: (child, index, animation) => Material(color: ArkaColors.card, elevation: 6, shadowColor: const Color(0x33000000), child: child),
            children: [for (var i = 0; i < _items.length; i++) row(i)],
          ),
        ),
      ArkaCaption(_locked
          ? 'Arka\'s rules need these items. Each one is ticked present on the job before Done.'
          : 'Each item is ticked present on the job before Done. An item that stands for a document shows "in Arka" when the job has it. Hold one and drag it to change the order.'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final before = _before;
    final lockedRequired = _locked && (before?.isRequired ?? true);
    final minFloor = _locked ? (before?.min ?? 1) : 1;
    final photoCounts = {...proofPhotoCounts, if (_f.min != null) _f.min!}.toList()..sort();
    void clearProblem() => setState(() => _problem = null);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: _isNew ? 'New proof' : (_f.label.trim().isEmpty ? 'Proof' : _f.label.trim()),
        subtitle: _locked
            ? (_f.type == 'photo'
                ? 'Arka\'s rules need this one. Its words can change, and it can ask for more photos.'
                : 'Arka\'s rules need this one. Its words can change; the rest stays as the rules need it.')
            : 'What Done asks for on this step, on every job.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'What to ask for',
              child: ArkaFieldText(controller: _label, hint: 'Receipt photo', onChanged: (_) => clearProblem()),
            ),
          ]),
          ArkaLabel('Kind', trailing: _locked ? const Icon(ArkaIcons.lock, size: 14, color: ArkaColors.ink3) : null),
          ArkaChips(children: [
            for (final t in proofTypes)
              if (!_locked || _f.type == t)
                ArkaChip(proofTypeWords(t), state: _f.type == t ? ArkaChipState.on : ArkaChipState.plain, onTap: _locked || _f.type == t ? null : () => _setType(t)),
          ]),
          if (_f.type == 'photo') ...[
            const ArkaLabel('Photos, at least'),
            ArkaChips(children: [
              for (final n in photoCounts)
                ArkaChip('$n',
                    state: (_f.min ?? 1) == n ? ArkaChipState.on : ArkaChipState.plain,
                    onTap: n < minFloor ? null : () => setState(() => _f = _f.copyWith(min: n))),
            ]),
          ],
          if (_f.type == 'number') ...[
            const ArkaLabel('Unit'),
            ArkaForm(children: [
              ArkaField(
                label: 'After the number',
                child: _locked
                    ? Text(_unit.text.isEmpty ? 'None' : _unit.text, style: ArkaType.fieldValue)
                    : ArkaFieldText(controller: _unit, hint: 'kW', textCapitalization: TextCapitalization.none, onChanged: (_) => clearProblem()),
              ),
            ]),
            if (!_locked)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: ArkaChips(children: [
                  for (final u in proofUnits)
                    ArkaChip(u, state: _unit.text.trim() == u ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _unit.text = u)),
                  ArkaChip('None', state: _unit.text.trim().isEmpty ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _unit.text = '')),
                ]),
              ),
          ],
          if (_f.type == 'text') ...[
            ArkaLabel('Check', trailing: _locked ? const Icon(ArkaIcons.lock, size: 14, color: ArkaColors.ink3) : null),
            ArkaChips(children: [
              for (final (c, words) in const [(TextCheck.any, 'Any text'), (TextCheck.digits, 'Digits only'), (TextCheck.exact, 'A set number of digits'), (TextCheck.pattern, 'A pattern')])
                if (!_locked || _check == c)
                  ArkaChip(words, state: _check == c ? ArkaChipState.on : ArkaChipState.plain, onTap: _locked ? null : () => setState(() => _check = c)),
            ]),
            if (_check == TextCheck.exact) ...[
              const ArkaGap(10),
              ArkaForm(children: [
                ArkaField(
                  label: 'How many digits',
                  child: _locked
                      ? Text(_digits.text, style: ArkaType.fieldValue)
                      : ArkaFieldText(controller: _digits, hint: '16', keyboardType: TextInputType.number, onChanged: (_) => clearProblem()),
                ),
              ]),
            ],
            if (_check == TextCheck.pattern) ...[
              const ArkaGap(10),
              ArkaForm(children: [
                ArkaField(
                  label: 'Pattern (a regular expression)',
                  child: _locked
                      ? Text(_pattern.text, style: ArkaType.fieldValue)
                      : ArkaFieldText(controller: _pattern, hint: r'^[A-Z]{2}[0-9]{8}$', textCapitalization: TextCapitalization.none, onChanged: (_) => clearProblem()),
                ),
              ]),
            ],
          ],
          if (_f.type == 'choice') ...[
            const ArkaLabel('Options, one on each line'),
            _locked
                ? ArkaCard(child: Text((_f.options ?? const <String>[]).join('\n'), style: ArkaType.textArea))
                : ArkaTextArea(hint: 'Paid in cash\nPaid online', controller: _options, lines: 3, margin: const EdgeInsets.symmetric(horizontal: 16), onChanged: (_) => clearProblem()),
          ],
          if (_f.type == 'checklist') _checklist(),
          const ArkaLabel('Done waits for it'),
          ArkaGroup(inset: ArkaInset.none, children: [
            ArkaCell(
              title: 'Required',
              subtitle: lockedRequired
                  ? 'Done is refused until it is in. Arka\'s rules need it.'
                  : _f.type == 'checklist'
                      ? (_f.isRequired ? 'Done is refused until every item is ticked' : 'Optional: the items are offered, not needed for Done')
                      : (_f.isRequired ? 'Done is refused until it is in' : 'Optional: asked for, not needed for Done'),
              trailing: Opacity(
                opacity: lockedRequired ? 0.5 : 1,
                child: ArkaSwitch(
                  value: _f.isRequired,
                  onChanged: lockedRequired && _f.isRequired ? null : (v) => setState(() => _f = _f.copyWith(isRequired: v)),
                ),
              ),
            ),
          ]),
          if (_problem != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(_problem!, style: ArkaType.subRed)),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            ArkaButton(_isNew ? 'Add this proof' : 'Done', block: true, onPressed: _save),
            if (!_isNew && canRemoveProof(widget.field!))
              ArkaButton('Take it off the step', kind: ArkaButtonKind.red, block: true, onPressed: () => Navigator.pop(context, const ProofEdit.removed())),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
          if (_locked) const ArkaCaption('A lock marks what Arka\'s rules need, so it stays on the step.', center: true),
        ],
      ),
    );
  }
}

/// What the item sheet decided: the item as saved, or taken off.
class ChecklistItemEdit {
  const ChecklistItemEdit.saved(ChecklistItem this.item) : removed = false;
  const ChecklistItemEdit.removed()
      : item = null,
        removed = true;

  final ChecklistItem? item;
  final bool removed;
}

/// One item of a checklist: its words, and the document it stands for (optional), so the job can show
/// "in Arka" beside it when the job has that document. Picking a document fills in empty words.
class ChecklistItemSheet extends StatefulWidget {
  const ChecklistItemSheet({super.key, this.item, this.taken = const [], this.otherLabels = const []});

  /// Null for a new item.
  final ChecklistItem? item;

  /// The keys on the checklist, so a new item gets its own.
  final List<String> taken;

  /// The other items' words, lower case.
  final List<String> otherLabels;

  @override
  State<ChecklistItemSheet> createState() => _ChecklistItemSheetState();
}

class _ChecklistItemSheetState extends State<ChecklistItemSheet> {
  late final _label = TextEditingController(text: widget.item?.label ?? '');
  late String? _kind = widget.item?.documentKind;
  String? _problem;

  bool get _isNew => widget.item == null;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _pick(String? kind) {
    setState(() {
      _problem = null;
      // the words follow the document while they are empty or still the last document's words
      final words = _label.text.trim();
      if (kind != null && (words.isEmpty || (_kind != null && words == documentKindWords(_kind!)))) _label.text = documentKindWords(kind);
      _kind = kind;
    });
  }

  void _save() {
    final label = _label.text.trim();
    final problem = checklistItemProblem(label, otherLabels: widget.otherLabels);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final item = widget.item;
    Navigator.pop(
      context,
      ChecklistItemEdit.saved(item == null
          ? ChecklistItem(key: checklistKeyFor(label, widget.taken), label: label, documentKind: _kind)
          : item.copyWith(label: label, documentKind: _kind ?? '')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: _isNew ? 'New item' : (widget.item!.label.trim().isEmpty ? 'Item' : widget.item!.label.trim()),
        subtitle: 'One paper of the file, ticked present on the job.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'What to tick',
              child: ArkaFieldText(controller: _label, hint: 'Feasibility letter', onChanged: (_) => setState(() => _problem = null)),
            ),
          ]),
          const ArkaLabel('In Arka as'),
          ArkaChips(children: [
            ArkaChip('No document', state: _kind == null ? ArkaChipState.on : ArkaChipState.plain, onTap: () => _pick(null)),
            for (final k in checklistDocumentKinds)
              ArkaChip(documentKindWords(k), state: _kind == k ? ArkaChipState.on : ArkaChipState.plain, onTap: () => _pick(k)),
          ]),
          const ArkaCaption('With a document, the job shows "in Arka" beside the item when it has that document, so nobody looks for it twice.'),
          if (_problem != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(_problem!, style: ArkaType.subRed)),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            ArkaButton(_isNew ? 'Add this item' : 'Done', block: true, onPressed: _save),
            if (!_isNew) ArkaButton('Take it off the list', kind: ArkaButtonKind.red, block: true, onPressed: () => Navigator.pop(context, const ChecklistItemEdit.removed())),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}
