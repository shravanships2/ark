import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_words.dart';

/// Add a lead (Quick add): name, phone and area in about 10 seconds, where it came from, and anything
/// already known. Saving calls lead_create, which makes the first call (due in 5 minutes of office time)
/// and refuses a number that already has an open or Later lead; then the new lead's page opens.
class AddLeadScreen extends ConsumerStatefulWidget {
  const AddLeadScreen({super.key});

  @override
  ConsumerState<AddLeadScreen> createState() => _AddLeadScreenState();
}

class _AddLeadScreenState extends ConsumerState<AddLeadScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _bill = TextEditingController();
  final _units = TextEditingController();
  final _wants = TextEditingController();
  final _referrer = TextEditingController();
  final _campaign = TextEditingController();
  final _secondName = TextEditingController();
  final _secondPhone = TextEditingController();
  String _source = 'call';
  bool? _ownHouse;
  String? _discom;
  String _payWay = 'not_asked';
  String? _owner;
  bool _more = false;
  bool _busy = false;
  String? _error;
  String? _duplicateId;

  @override
  void dispose() {
    for (final c in [_name, _phone, _area, _address, _bill, _units, _wants, _referrer, _campaign, _secondName, _secondPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _save(String? meId) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _duplicateId = null;
    });
    if (!(_form.currentState?.validate() ?? false)) return;
    // Taken before any wait: the screen may change while the server works.
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final bill = numberFrom(_bill.text);
    final units = numberFrom(_units.text);
    final secondPhone = cleanPhone(_secondPhone.text);
    final details = <String, dynamic>{
      if (_text(_address) != null) 'address': _text(_address),
      if (_ownHouse != null) 'own_house': _ownHouse,
      if (bill != null) 'monthly_bill': bill,
      if (units != null) 'monthly_units': units.round(),
      if (_discom != null) 'discom': _discom,
      if (_payWay != 'not_asked') 'pay_way': _payWay,
      if (_text(_wants) != null) 'wants': _text(_wants),
      if (_text(_secondName) != null) 'second_contact_name': _text(_secondName),
      if (secondPhone != null) 'second_contact_phone': secondPhone,
      if (_source == 'referral' && _text(_referrer) != null) 'referrer_name': _text(_referrer),
      if (_text(_campaign) != null) 'campaign': _text(_campaign),
    };
    setState(() => _busy = true);
    try {
      final lead = await repo.create(
        name: _name.text.trim(),
        phone: cleanPhone(_phone.text) ?? _phone.text,
        area: _text(_area),
        source: _source,
        details: details,
        owner: _owner == null || _owner == meId ? null : _owner,
      );
      container.invalidate(leadListProvider);
      router.go('/leads/${lead.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = LeadsRepository.explain(e);
        _duplicateId = LeadsRepository.duplicateLeadId(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final me = ref.watch(meProvider).valueOrNull;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final others = [
      for (final p in staff?.leadWorkers ?? const <StaffMember>[])
        if (p.id != me?.id) p,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Add a lead')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          FormWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!rights.canWork && ref.watch(myRightsProvider).hasValue)
                const Note(icon: Icons.info_outline, text: 'Your role does not add leads. Ask Anjali or Shravan.', gold: true),
              const SectionLabel('Contact'),
              FormBox(
                controller: _name,
                label: 'Name',
                autofocus: true,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the name.' : null,
              ),
              FormBox(
                controller: _phone,
                label: 'Mobile number',
                keyboard: TextInputType.phone,
                validator: (v) => cleanPhone(v ?? '') == null ? 'Enter a 10-digit mobile number.' : null,
              ),
              FormBox(controller: _area, label: 'Area', hint: 'Kamla Nagar, Sikandra, Dayal Bagh'),
              const SectionLabel('Where it came from'),
              OneOf<String>(
                options: LeadWords.sources,
                value: _source,
                onChanged: (v) => setState(() => _source = v ?? _source),
              ),
              if (_source == 'referral') ...[
                const SizedBox(height: 12),
                FormBox(controller: _referrer, label: 'Who referred them'),
              ],
              if (_source == 'website' || _source == 'meta_form' || _source == 'whatsapp') ...[
                const SizedBox(height: 12),
                FormBox(controller: _campaign, label: 'Campaign or ad, if known'),
              ],
              if (rights.canAssign && me != null && staff != null) ...[
                const SectionLabel('Who works it'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButtonFormField<String>(
                    value: _owner ?? me.id,
                    items: [
                      DropdownMenuItem(value: me.id, child: const Text('You')),
                      for (final p in others) DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() => _owner = v),
                  ),
                ),
                const Caption('The first call goes to whoever works it. They get a push now.'),
              ],
              if (!_more)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _more = true),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('What you already know: bill, own house, DISCOM, how they pay'),
                    ),
                  ),
                ),
              if (_more) ...[
                const SectionLabel('What you know so far'),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text('Own house or rented?', style: TextStyle(fontSize: 14, color: ArkaColors.ink2)),
                ),
                OneOf<bool>(
                  options: const {true: 'Own house', false: 'Rented'},
                  value: _ownHouse,
                  canClear: true,
                  onChanged: (v) => setState(() => _ownHouse = v),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: FormBox(
                      controller: _bill,
                      label: 'Monthly bill',
                      keyboard: TextInputType.number,
                      suffix: '₹',
                      validator: (v) => (v ?? '').trim().isNotEmpty && numberFrom(v!) == null ? 'Rupees, in figures' : null,
                    ),
                  ),
                  Expanded(
                    child: FormBox(
                      controller: _units,
                      label: 'Or units a month',
                      keyboard: TextInputType.number,
                      validator: (v) => (v ?? '').trim().isNotEmpty && numberFrom(v!) == null ? 'Units, in figures' : null,
                    ),
                  ),
                ]),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text('DISCOM', style: TextStyle(fontSize: 14, color: ArkaColors.ink2)),
                ),
                OneOf<String>(
                  options: {for (final d in LeadWords.discoms) d: d},
                  value: _discom,
                  canClear: true,
                  onChanged: (v) => setState(() => _discom = v),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Text('How will they pay?', style: TextStyle(fontSize: 14, color: ArkaColors.ink2)),
                ),
                OneOf<String>(
                  options: LeadWords.payWays,
                  value: _payWay,
                  onChanged: (v) => setState(() => _payWay = v ?? 'not_asked'),
                ),
                const SizedBox(height: 14),
                FormBox(controller: _address, label: 'Address', lines: 2),
                FormBox(controller: _wants, label: 'What they want, if they know', hint: 'A size, a quote before the survey, backup for power cuts', lines: 2),
                Row(children: [
                  Expanded(child: FormBox(controller: _secondName, label: 'Second contact')),
                  Expanded(
                    child: FormBox(
                      controller: _secondPhone,
                      label: 'Their number',
                      keyboard: TextInputType.phone,
                      validator: (v) => (v ?? '').trim().isNotEmpty && cleanPhone(v!) == null ? '10-digit mobile' : null,
                    ),
                  ),
                ]),
              ],
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              if (_duplicateId != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(onPressed: () => context.go('/leads/$_duplicateId'), child: const Text('Open that lead')),
                  ),
                ),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: ActionBar(
        label: 'Save the lead',
        busy: _busy,
        onPressed: rights.canWork ? () => _save(me?.id) : null,
        note: 'Saving makes the first call, due in 5 minutes of office time.',
      ),
    );
  }
}
