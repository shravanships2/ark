import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import 'customers_models.dart';
import 'customers_repository.dart';

/// The stage tile of a customer's latest job: the stage's icon in mint, gray without a job to open, red when
/// it was cancelled.
class CustomerStageTile extends StatelessWidget {
  const CustomerStageTile({super.key, required this.stage, this.cancelled = false});

  final String? stage;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final n = stageNumber(stage);
    if (cancelled) return const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.softRed);
    if (n == 0) return const ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.softGray);
    return ArkaTile(child: IconTheme(data: const IconThemeData(color: ArkaColors.tintDark), child: stageIcon(n, size: 17)));
  }
}

/// Customers (sprint 3a): everyone who booked, from `customer_list`: search by name, phone, area, job or
/// consumer number, and filter by the latest job's stage, the DISCOM and how they pay. Each opens the customer
/// page. A list on the phone (from More), a table on Windows. [initial] sets the filter it starts with (a
/// screenshot).
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key, this.initial = const CustomerFilter()});

  final CustomerFilter initial;

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  late CustomerFilter _filter = widget.initial;
  late final _search = TextEditingController(text: widget.initial.query);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(customerListProvider);
    try {
      await container.read(customerListProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  /// One filter's choices in a sheet; null is "all".
  Future<void> _pick(String title, List<(String?, String)> options, String? current, void Function(String?) chosen) async {
    final picked = await showArkaSheet<(String?,)>(
      context,
      builder: (sheet) => ArkaSheet(title: title, children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final (value, words) in options)
            ArkaCell(
              title: words,
              trailing: value == current ? const Icon(ArkaIcons.check, size: 20, color: ArkaColors.tint) : null,
              onTap: () => Navigator.pop(sheet, (value,)),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
        ),
      ]),
    );
    if (picked != null && mounted) setState(() => chosen(picked.$1));
  }

  void _open(CustomerRow c) => context.push('/customers/${c.leadId}');

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(customerListProvider);
    final all = async.valueOrNull;
    final shown = all == null ? const <CustomerRow>[] : filterCustomers(all, _filter);
    final numbers = customerNumbers(shown);
    final wide = ArkaFrame.isWide(context);
    final f = _filter;

    final stageChip = ArkaChip(
      f.stage == null ? 'Stage: all' : 'Stage: ${stageWords(f.stage)}',
      state: f.stage == null ? ArkaChipState.plain : ArkaChipState.on,
      trailing: ArkaIcons.chevronDown,
      onTap: () => _pick('Stage of the latest job', [(null, 'All stages'), for (var i = 0; i < jobStageKeys.length; i++) (jobStageKeys[i], stageNames[i])], f.stage,
          (v) => _filter = _filter.copyWith(stage: v, clearStage: v == null)),
    );
    final discomChip = ArkaChip(
      f.discom == null ? 'DISCOM: all' : discomShort(f.discom),
      state: f.discom == null ? ArkaChipState.plain : ArkaChipState.on,
      trailing: ArkaIcons.chevronDown,
      onTap: () => _pick('DISCOM', [(null, 'Both DISCOMs'), for (final d in discoms) (d, d)], f.discom, (v) => _filter = _filter.copyWith(discom: v, clearDiscom: v == null)),
    );
    final payChip = ArkaChip(
      f.payWay == null ? 'Pays by: all' : payWayWords(f.payWay),
      state: f.payWay == null ? ArkaChipState.plain : ArkaChipState.on,
      trailing: ArkaIcons.chevronDown,
      onTap: () => _pick('How they pay', [(null, 'Every way'), for (final p in payWays) (p, payWayWords(p))], f.payWay,
          (v) => _filter = _filter.copyWith(payWay: v, clearPayWay: v == null)),
    );
    final hasFilter = f.stage != null || f.discom != null || f.payWay != null;
    final clearChip = ArkaChip('Clear', icon: ArkaIcons.close, onTap: () => setState(() => _filter = CustomerFilter(query: _filter.query)));
    void onSearch(String v) => setState(() => _filter = _filter.copyWith(query: v));

    final countWords = all == null
        ? null
        : (f.isEmpty
            ? (all.length == 1 ? '1 customer' : '${all.length} customers')
            : '${shown.length} of ${all.length} customers');
    final error = async.hasError && all == null ? CustomersRepository.explain(async.error!) : null;
    const moneyCaption = 'Money due is what is due now and unpaid; it shows to those who see the money of the job.';

    if (wide) {
      final sub = countWords == null
          ? 'Everyone who booked'
          : [
              countWords,
              if (numbers.due > 0) '${numbers.due} with money due, ${rupees(numbers.dueTotal)}',
              if (numbers.tickets > 0) numbers.tickets == 1 ? '1 with an open service ticket' : '${numbers.tickets} with an open service ticket',
            ].join(' · ');
      return ArkaWinPage(onRefresh: _refresh, children: [
        ArkaTop(title: 'Customers', sub: sub, actions: [
          ArkaWinSearch(hint: 'Name, phone, area, job or consumer number', controller: _search, onChanged: onSearch),
        ]),
        ArkaChips(padding: EdgeInsets.zero, children: [stageChip, discomChip, payChip, if (hasFilter) clearChip]),
        if (error != null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: error, margin: EdgeInsets.zero)
        else if (all == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)))
        else if (shown.isEmpty)
          ArkaNote(
            icon: ArkaIcons.search,
            text: all.isEmpty ? 'No customers yet. A lead becomes a customer when it is won.' : 'No customer answers this search and these filters.',
            margin: EdgeInsets.zero,
          )
        else ...[
          ArkaTable(
            columns: const [
              ArkaTableColumn('Customer', flex: 1.5),
              ArkaTableColumn('Phone', width: 130),
              ArkaTableColumn('Latest job', flex: 1.3),
              ArkaTableColumn('DISCOM', width: 90),
              ArkaTableColumn('Pays by', width: 100),
              ArkaTableColumn('Money due', width: 110, right: true),
              ArkaTableColumn('Service', width: 110),
              ArkaTableColumn('Referred', width: 80, right: true),
            ],
            rows: [
              for (final c in shown)
                ArkaTableRow([
                  ArkaTableName(c.name, line: [c.area, c.consumerNo == null ? null : 'Consumer ${c.consumerNo}'].whereType<String>().join(' · '), onTap: () => _open(c)),
                  ArkaTableText(c.phone == null ? '' : spacedPhone(c.phone!), tabular: true),
                  Row(children: [
                    CustomerStageTile(stage: c.stage, cancelled: c.cancelled),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ArkaTableName(
                        c.jobNo == null ? 'Won' : (c.cancelled ? 'Cancelled' : stageWords(c.stage, name: c.stageName)),
                        line: c.jobNo == null ? null : [jobNoText(c.jobNo), if (c.jobs > 1) '${c.jobs} jobs'].join(' · '),
                      ),
                    ),
                  ]),
                  ArkaTableText(discomShort(c.discom)),
                  ArkaTableText(payWayWords(c.payWay)),
                  ArkaTableText(c.moneyDue > 0 ? rupees(c.moneyDue) : '', bold: c.moneyDue > 0, tabular: true),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: c.openTickets > 0 ? ArkaTag(c.openTickets == 1 ? '1 open' : '${c.openTickets} open', status: ArkaStatus.cust, small: true) : const SizedBox.shrink(),
                  ),
                  ArkaTableText(c.referredLeads > 0 ? '${c.referredLeads}' : '', tabular: true),
                ], attention: c.moneyDue > 0),
            ],
          ),
          Text(moneyCaption, style: ArkaType.tiny),
        ],
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Customers', back: 'Profile'),
      onRefresh: _refresh,
      children: [
        const ArkaGap(4),
        ArkaSearchField(hint: 'Name, phone, job or consumer number', controller: _search, onChanged: onSearch),
        const ArkaGap(10),
        ArkaChips(children: [stageChip, discomChip, payChip, if (hasFilter) clearChip]),
        if (error != null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: error)
        else if (all == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)))
        else ...[
          ArkaLabel(countWords ?? 'Customers', trailing: numbers.due > 0 ? Text('${numbers.due} with money due', style: ArkaType.small.copyWith(color: ArkaColors.late)) : null),
          ArkaGroup(children: [
            if (shown.isEmpty)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.search, color: ArkaTileColor.softGray),
                title: all.isEmpty ? 'No customers yet' : 'Nobody answers this search',
                subtitle: all.isEmpty ? 'A lead becomes a customer when it is won.' : 'Try fewer words, or clear the filters.',
              ),
            for (final c in shown)
              ArkaCell(
                leading: CustomerStageTile(stage: c.stage, cancelled: c.cancelled),
                title: c.name,
                subtitle: c.line,
                value: c.moneyDue > 0 ? '${rupees(c.moneyDue)} due' : null,
                trailing: c.openTickets > 0 ? ArkaTag(c.openTickets == 1 ? '1 ticket' : '${c.openTickets} tickets', status: ArkaStatus.cust, small: true) : null,
                chevron: true,
                onTap: () => _open(c),
              ),
          ]),
          const ArkaCaption(moneyCaption),
        ],
      ],
    );
  }
}
