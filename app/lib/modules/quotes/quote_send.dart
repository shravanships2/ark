import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../../core/whatsapp_file.dart';
import '../leads/leads_models.dart';
import '../leads/leads_repository.dart';
import '../settings/settings_models.dart' show CompanyDetails;
import 'quote_engine.dart';
import 'quote_models.dart';
import 'quote_pdf.dart';
import 'quote_picker.dart' show SheetHead, showQuoteSheet;
import 'quote_repository.dart';
import 'quote_rules.dart';
import 'quote_words.dart';

/// Preview and send (solution section 20; section 19, Part 5, stage 1): the PDF as the customer gets it, Short or
/// Full; its file name; the message, filled in by Arka and changeable for this send; Send on WhatsApp, which opens
/// the customer's chat in WhatsApp Business on the phone with the PDF attached and the message under it, and on the
/// PC puts the PDF on the clipboard as a file and opens his chat with the message typed in (Ctrl+V attaches it). Back in Arka, "Did it go?" and Yes, sent starts the follow-ups. Pops with the words to
/// show, or null.

/// The pages of a PDF as pictures, for the preview. Tests put their own in (no platform to draw on there).
final quotePdfPagesProvider = Provider<Future<List<Uint8List>> Function(Uint8List)>((ref) => (bytes) async {
      final out = <Uint8List>[];
      await for (final page in Printing.raster(bytes, dpi: 110)) {
        out.add(await page.toPng());
      }
      return out;
    });

/// The PDF of an option or a quote, from what Arka knows: the lead, the copy of the parts, Settings.
QuoteDoc quoteDocOf({
  required LeadRow lead,
  required QuoteDraft draft,
  required QuoteSettings settings,
  required CompanyDetails company,
  required int validDays,
  required DateTime now,
  String? quoteNo,
  DateTime? madeAt,
  DateTime? validUntil,
  String? execName,
  String? execPhone,
  String? kind,
  bool contactOffice = false,
  String? contactRole,
}) {
  final f = figuresOf(draft, monthlyUnits: lead.monthlyUnits?.toDouble(), monthlyBill: lead.monthlyBill?.toDouble(), sanctionedKw: lead.sanctionedKw, settings: settings);
  final made = madeAt ?? now;
  final phones = company.phone.split(RegExp(r'[,/;]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  final k = kind ?? draft.pdfKind ?? settings.pdf;
  // a person with no phone in People cannot be called from the quote: the office number goes on it
  final office = contactOffice || execPhone == null || execPhone.trim().isEmpty;
  return QuoteDoc(
    quoteNo: quoteNo ?? 'Draft',
    date: made,
    validUntil: validUntil ?? validUntilOf(made, validDays),
    customer: lead.name,
    place: _place(lead),
    draft: draft,
    figures: f,
    execName: office ? 'ST Green office' : (execName ?? 'ST Green'),
    execPhone: office ? null : execPhone,
    discom: lead.discom,
    connection: lead.sanctionedKw == null ? null : '${kwText(lead.sanctionedKw!)} kW, ${phaseWord(lead.phase)}',
    monthlyBill: lead.monthlyBill?.toDouble(),
    companyName: company.name.isEmpty ? 'ST Green Energy' : company.name,
    companyAddress: company.address,
    companyPhones: phones,
    gstin: company.gstin,
    words: settings.words,
    kind: k,
    front: frontOf(draft, settings),
    pages: pagesOf(draft, settings, k),
    segment: draft.segment,
    contactOffice: office,
    contactRole: office ? null : contactRole,
  );
}

/// Whom the customer calls from a quote (note 118): the person picked in the quote form, or the office (null); by
/// default the lead's executive, else the office.
String? contactIdOf(QuoteDraft d, LeadRow lead) {
  final c = d.terms['contact'];
  if (c is Map) return c['kind'] == 'person' && c['staff_id'] is String ? c['staff_id'] as String : null;
  return lead.ownerId;
}

/// A person's work in a word on the quote: "sales executive" for an executive; anyone else is "ST Green".
String? contactRoleOf(StaffMember? m) => m != null && m.isExecutive ? 'sales executive' : null;

/// Where the customer lives, as page 1 says it: "Kamla Nagar, Agra".
String _place(LeadRow lead) {
  final area = (lead.area ?? '').trim();
  // Torrent Power serves Agra city; otherwise the area says where it is
  final city = RegExp(r'agra|mathura|firozabad|hathras', caseSensitive: false).hasMatch(area) ? '' : (lead.discom == 'Torrent Power' ? 'Agra' : '');
  return [area, if (city.isNotEmpty) city].where((s) => s.isNotEmpty).join(', ');
}

/// The message's blanks for a quote.
Map<String, String?> messageValues({required LeadRow lead, required QuoteDraft draft, required QuoteFigures f, required String quoteNo, required DateTime validUntil, String? staff, String? staffPhone, String? company, String? changes}) => {
      'name': lead.name,
      'size': draft.systemKw == null ? null : '${kwText(draft.systemKw!)} kW',
      'type': systemTypeLower(draft.systemType),
      'quote_no': quoteNo,
      'pay': inr(f.pay),
      'subsidy': inr(f.subsidy),
      'net': inr(f.net),
      'saves': inr(f.saveMonth),
      'valid_until': '${validUntil.day} ${const ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][validUntil.month]} ${validUntil.year}',
      'staff': staff,
      'staff_phone': staffPhone,
      'company': company,
      'changes': changes,
    };

class QuoteSendPage extends ConsumerStatefulWidget {
  const QuoteSendPage({super.key, required this.leadId, required this.lineId});

  final String leadId;
  final String lineId;

  @override
  ConsumerState<QuoteSendPage> createState() => _QuoteSendPageState();
}

class _QuoteSendPageState extends ConsumerState<QuoteSendPage> {
  QuoteRow? _quote;
  String? _kind;
  Uint8List? _bytes;
  List<Uint8List>? _pages;
  String? _error;
  bool _busy = false;
  bool _editing = false;
  final _message = TextEditingController();
  bool _messageSet = false;
  final _pager = PageController(viewportFraction: 0.86);
  int _page = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_issue());
  }

  @override
  void dispose() {
    _message.dispose();
    _pager.dispose();
    super.dispose();
  }

  Future<void> _issue() async {
    try {
      final q = await ref.read(quoteRepositoryProvider).issue(widget.lineId);
      if (mounted) setState(() => _quote = q);
    } catch (e) {
      if (mounted) setState(() => _error = QuoteRepository.explain(e));
    }
  }

  Future<void> _draw(QuoteDoc doc) async {
    final kind = doc.kind;
    try {
      final bytes = await buildQuotePdf(doc);
      if (!mounted || kind != (_kind ?? doc.kind)) return;
      setState(() {
        _bytes = bytes;
        _pages = null;
      });
      final pages = await ref.read(quotePdfPagesProvider)(bytes);
      if (mounted && identical(bytes, _bytes)) setState(() => _pages = pages);
    } catch (e) {
      if (mounted) setState(() => _error = 'The PDF could not be drawn: $e');
    }
  }

  Future<File> _file(String name, {bool keep = false}) async {
    Directory dir;
    if (!kIsWeb && Platform.isWindows && keep) {
      final docs = await getApplicationDocumentsDirectory();
      dir = Directory('${docs.path}${Platform.pathSeparator}Arka Quotes');
      if (!await dir.exists()) await dir.create(recursive: true);
    } else {
      dir = await getTemporaryDirectory();
    }
    final file = File('${dir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(_bytes!, flush: true);
    return file;
  }

  Future<void> _send(LeadRow lead, String name, {bool whatsapp = true}) async {
    if (_bytes == null || _quote == null) return;
    setState(() => _busy = true);
    try {
      final text = _message.text.trim();
      final phone = lead.phones.isEmpty ? '' : lead.phones.first.replaceAll(RegExp(r'\D'), '');
      final wa = phone.length == 10 ? '91$phone' : phone;
      final first = lead.name.split(' ').first;
      String line;
      if (!kIsWeb && Platform.isAndroid) {
        // his chat in WhatsApp Business (or WhatsApp) with the PDF and the message as its caption (note 102); the
        // share list only when neither app is there, the number is missing, or "Share another way"
        final file = await _file(name);
        final how = whatsapp && wa.isNotEmpty ? await WhatsAppFile.androidSend(path: file.path, text: text, phone: wa) : 'share';
        if (how == 'business' || how == 'whatsapp') {
          line = '$first\'s chat opened in ${how == 'business' ? 'WhatsApp Business' : 'WhatsApp'} with the PDF and the message under it. Say Yes once you tapped Send there.';
        } else {
          await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf', name: name)], text: text, subject: name.replaceAll('.pdf', ''));
          line = 'Arka cannot see WhatsApp. Say Yes once you tapped Send there.';
        }
      } else {
        // the PC: the PDF on the clipboard as a file and his chat open with the message typed in, so Ctrl+V attaches
        // the PDF with the message (note 102); if Windows will not take the file, the old way: the PDF in
        // Documents, Arka Quotes, the message copied
        final file = await _file(name, keep: true);
        final copied = whatsapp && await WhatsAppFile.windowsCopyFile(file.path);
        if (!copied) await Clipboard.setData(ClipboardData(text: text));
        if (whatsapp && wa.isNotEmpty) {
          final app = Uri.parse('whatsapp://send?phone=$wa&text=${Uri.encodeComponent(text)}');
          var opened = false;
          try {
            opened = await launchUrl(app, mode: LaunchMode.externalApplication);
          } catch (_) {
            opened = false;
          }
          if (!opened) await launchUrl(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
        }
        if (!copied && !kIsWeb && Platform.isWindows) {
          try {
            await Process.run('explorer.exe', ['/select,', file.path]);
          } catch (_) {}
        }
        line = copied
            ? '$first\'s chat is open with the message typed in. Press Ctrl+V there: the PDF attaches with the message. Then Enter.'
            : 'The PDF is in Documents, Arka Quotes, and the message is copied. Drop the PDF into $first\'s chat, paste the message (Ctrl+V), then Enter.';
      }
      if (!mounted) return;
      final went = await showQuoteSheet<bool>(
        context,
        builder: (ctx) => ArkaSheet(children: [
          SheetHead('Did it go to $first?', line: line),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(children: [
              Expanded(child: ArkaButton('Not yet', kind: ArkaButtonKind.gray, onPressed: () => Navigator.pop(ctx, false))),
              const SizedBox(width: 10),
              Expanded(child: ArkaButton('Yes, sent', onPressed: () => Navigator.pop(ctx, true))),
            ]),
          ),
        ]),
      );
      if (went != true || !mounted) return;
      final repo = ref.read(quoteRepositoryProvider);
      final q = _quote!;
      if (q.status == 'not_sent') await repo.markSent(q.id, how: whatsapp ? 'whatsapp' : 'by_hand');
      unawaited(repo.keepPdf(widget.leadId, q.id, name, _bytes!).catchError((_) {}));
      if (mounted) Navigator.of(context).pop('Quote ${quoteNoShort(q.quoteNo)} sent to $first');
    } catch (e) {
      if (mounted) setState(() => _error = QuoteRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _later() async {
    final q = _quote;
    if (q != null && _bytes != null) {
      unawaited(ref.read(quoteRepositoryProvider).keepPdf(widget.leadId, q.id, 'quote.pdf', _bytes!).catchError((_) {}));
    }
    if (mounted) Navigator.of(context).pop(q == null ? null : 'Quote ${quoteNoShort(q.quoteNo)} is ready to send');
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(leadPageProvider(widget.leadId)).valueOrNull;
    final settings = ref.watch(quoteSettingsProvider).valueOrNull;
    final bits = ref.watch(quoteSalesBitsProvider).valueOrNull;
    final now = ref.watch(clockProvider)();
    final line = page?.lines.where((l) => l.id == widget.lineId).firstOrNull;
    final q = _quote;
    final draft0 = q == null || line == null
        ? null
        : (q.parts == null
            ? QuoteDraft.fromLine(line.raw)
            : QuoteDraft.fromLine({...line.raw, 'parts': q.parts, 'terms': q.terms ?? line.raw['terms'], 'price': q.price, 'discount': q.discount, 'system_kw': q.systemKw}));
    final contactId = draft0 == null || page == null ? null : contactIdOf(draft0, page.lead);
    final contactA = ref.watch(staffContactProvider(contactId));
    final contact = contactA.valueOrNull;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    // the contact's name and phone go on the PDF and in the message: wait for them (or their error)
    final waiting = contactId != null && !contactA.hasValue && !contactA.hasError;
    if (page == null || settings == null || bits == null || line == null || q == null || draft0 == null || waiting) {
      return ArkaPage(
        navBar: const ArkaNavBar(back: 'Option', title: 'Preview'),
        children: [
          if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!) else const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
        ],
      );
    }
    final lead = page.lead;
    final draft = draft0;
    final kind = _kind ?? q.pdfKind ?? draft.pdfKind ?? settings.pdf;
    final doc = quoteDocOf(
      lead: lead,
      draft: draft,
      settings: settings,
      company: bits.company,
      validDays: bits.validDays,
      now: now,
      quoteNo: q.quoteNo,
      madeAt: q.madeAt,
      validUntil: q.validUntil,
      execName: contact?.name ?? staff?.nameOf(contactId, nobody: 'ST Green'),
      execPhone: contact?.phone,
      kind: kind,
      contactOffice: contactId == null,
      contactRole: contactRoleOf(staff?.byId(contactId)),
    );
    if (_bytes == null && _error == null && (_kind == null || _kind == kind)) {
      _kind = kind;
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_draw(doc)));
    }
    final name = pdfFileName(q.quoteNo, lead.name, optionName(draft));
    final msgKind = messageKind(q, page.quotes);
    if (!_messageSet) {
      _messageSet = true;
      _message.text = fillMessage(
        settings.message(msgKind),
        messageValues(
          lead: lead,
          draft: draft,
          f: doc.figures,
          quoteNo: q.quoteNo ?? '',
          validUntil: doc.validUntil,
          // with the office on the quote, the message still names the person who talks to him
          staff: doc.contactOffice ? (staff?.nameOf(lead.ownerId, nobody: doc.companyName) ?? doc.companyName) : doc.execName,
          staffPhone: doc.phone,
          company: doc.companyName,
          changes: q.changes,
        ),
      );
    }
    final first = lead.name.split(' ').first;
    final pageCount = doc.pageList.length;
    final phone = lead.phones.isEmpty ? '' : lead.phones.first;
    final wide = ArkaFrame.isWide(context);
    final children = <Widget>[
      const ArkaGap(8),
      ArkaSegmented<String>(
        items: [
          for (final k in const ['short', 'full']) ArkaSegment(k, '${pdfKindWord(k)} · ${pagesWord(pagesOf(draft, settings, k).length)}'),
        ],
        selected: kind,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        onSelect: (k) => setState(() {
          _kind = k;
          _bytes = null;
          _pages = null;
        }),
      ),
      const ArkaGap(12),
      SizedBox(
        height: wide ? 640 : 470,
        child: _pages == null
            ? Center(child: _error != null ? Text(_error!, style: ArkaType.sub) : const CircularProgressIndicator())
            : PageView(
                controller: _pager,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final png in _pages!)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: ArkaColors.sep)),
                        clipBehavior: Clip.antiAlias,
                        child: Image.memory(png, fit: BoxFit.contain),
                      ),
                    ),
                ],
              ),
      ),
      ArkaCaption('Page ${_page + 1} of $pageCount${_pages != null && _pages!.length > 1 ? ' · swipe for the next' : ''}', center: true),
      ArkaGroup(children: [
        ArkaCell(leading: const ArkaTile(icon: ArkaIcons.document), title: name, titleStyle: ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
      ]),
      ArkaLabel('The message · filled by Arka', action: _editing ? 'Done' : 'Edit', onAction: () => setState(() => _editing = !_editing)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _editing
            ? ArkaTextArea(hint: 'The message', controller: _message, lines: 8)
            : ArkaCard(margin: EdgeInsets.zero, child: Text(_message.text.replaceAll('*', ''), style: ArkaType.body)),
      ),
      ArkaCaption(switch (msgKind) {
        'revised' => 'A changed quote: the message says what changed.',
        'option' => 'Another option for $first: the message says it is one more.',
        'again' => 'This quote went before: the message says it is sent again.',
        _ => 'The first quote to $first: Quote Maker\'s message.',
      }),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
          title: '${lead.name}${phone.isEmpty ? '' : ' · $phone'}',
          subtitle: !kIsWeb && Platform.isAndroid ? 'Opens his chat in WhatsApp Business with the PDF' : 'Opens his chat; Ctrl+V there attaches the PDF',
        ),
      ]),
      if (q.isEstimate) const ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: 'Estimate, roof not seen: the visit had no photos.'),
      if (_error != null && _pages != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      const ArkaGap(16),
    ];
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: ArkaNavBar(back: line.text('letter') == null ? 'Option A' : 'Option ${line.text('letter')}', title: 'Preview'),
      body: ListView(children: children),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: ArkaColors.card, border: Border(top: BorderSide(color: ArkaColors.sep))),
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ArkaButton(_busy ? 'Opening WhatsApp' : 'Send on WhatsApp', icon: ArkaIcons.whatsapp, block: true, onPressed: _busy || _bytes == null ? null : () => _send(lead, name)),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            ArkaButton('Share another way', kind: ArkaButtonKind.plain, small: true, onPressed: _busy || _bytes == null ? null : () => _send(lead, name, whatsapp: false)),
            ArkaButton('Save for later', kind: ArkaButtonKind.plain, small: true, onPressed: _busy ? null : _later),
          ]),
        ]),
      ),
    );
  }
}

/// The live PDF beside the builder on the PC: drawn again a moment after each change.
class LiveQuotePdf extends ConsumerStatefulWidget {
  const LiveQuotePdf({super.key, required this.leadId, required this.draft, required this.version});

  final String leadId;
  final QuoteDraft? draft;

  /// Goes up with each change of the draft, so the PDF is drawn again.
  final int version;

  @override
  ConsumerState<LiveQuotePdf> createState() => _LiveQuotePdfState();
}

class _LiveQuotePdfState extends ConsumerState<LiveQuotePdf> {
  Timer? _timer;
  List<Uint8List>? _pages;
  int _drawn = -1;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _schedule(QuoteDoc doc) {
    _timer?.cancel();
    final v = widget.version;
    _timer = Timer(const Duration(milliseconds: 700), () async {
      try {
        final bytes = await buildQuotePdf(doc);
        final pages = await ref.read(quotePdfPagesProvider)(bytes);
        if (mounted) {
          setState(() {
            _pages = pages;
            _drawn = v;
            _error = null;
          });
        }
      } catch (e) {
        if (mounted) setState(() => _error = '$e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(leadPageProvider(widget.leadId)).valueOrNull;
    final settings = ref.watch(quoteSettingsProvider).valueOrNull;
    final bits = ref.watch(quoteSalesBitsProvider).valueOrNull;
    final d = widget.draft;
    final contactId = page == null || d == null ? null : contactIdOf(d, page.lead);
    final contactA = ref.watch(staffContactProvider(contactId));
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final contactReady = contactId == null || contactA.hasValue || contactA.hasError;
    if (page != null && settings != null && bits != null && d != null && contactReady && _drawn != widget.version) {
      final contact = contactA.valueOrNull;
      final doc = quoteDocOf(
        lead: page.lead,
        draft: d,
        settings: settings,
        company: bits.company,
        validDays: bits.validDays,
        now: ref.watch(clockProvider)(),
        quoteNo: page.lead.quoteFileNo == null ? null : '${page.lead.quoteFileNo}${d.letter == null ? '' : '-${d.letter}'}',
        execName: contact?.name ?? staff?.nameOf(contactId, nobody: 'ST Green'),
        execPhone: contact?.phone,
        contactOffice: contactId == null,
        contactRole: contactRoleOf(staff?.byId(contactId)),
      );
      _drawn = widget.version;
      WidgetsBinding.instance.addPostFrameCallback((_) => _schedule(doc));
    }
    return Container(
      color: ArkaColors.bg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(children: [
            Expanded(child: Text('The PDF, as ${page?.lead.name.split(' ').first ?? 'the customer'} gets it', style: ArkaType.winCardTitle)),
            Text('Live', style: ArkaType.caption.copyWith(color: ArkaColors.ok, fontWeight: FontWeight.w600)),
          ]),
        ),
        Expanded(
          child: _pages == null
              ? Center(child: _error != null ? Text(_error!, style: ArkaType.sub) : const CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
                  for (final png in _pages!)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: ArkaColors.sep)),
                      clipBehavior: Clip.antiAlias,
                      child: Image.memory(png, fit: BoxFit.fitWidth),
                    ),
                ]),
        ),
      ]),
    );
  }
}
