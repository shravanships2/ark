import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_repository.dart' show myPersonRightsProvider;
import 'lead_sheets.dart' show leadToast;
import 'leads_time.dart';

/// The roof design of a lead (request R95, 7 Dec 2026). SuryaX, the roof design app, keeps each plan on its
/// lead in `roof_plans`; when its design PDF is shared, the PDF goes to Google Drive and its link onto the
/// plan. The lead page shows one row for it, first on the Details tab: a tap opens the PDF here in Arka (the
/// first action), and SuryaX opens the plan itself (the second, for whoever has Use SuryaX, on a phone).
class RoofPlan {
  const RoofPlan({
    required this.id,
    required this.leadId,
    required this.version,
    required this.updatedAt,
    this.summary = const {},
    this.updatedBy,
    this.hasPdf = false,
    this.pdfAt,
    this.pdfVersion,
  });

  factory RoofPlan.fromMap(Map<String, dynamic> m) => RoofPlan(
        id: m['id'] as String,
        leadId: m['lead_id'] as String,
        version: (m['version'] as num?)?.toInt() ?? 1,
        updatedAt: DateTime.parse(m['updated_at'] as String),
        summary: m['summary'] is Map ? Map<String, dynamic>.from(m['summary'] as Map) : const {},
        updatedBy: m['updated_by'] as String?,
        hasPdf: ((m['pdf_file'] as String?) ?? '').isNotEmpty,
        pdfAt: m['pdf_at'] == null ? null : DateTime.parse(m['pdf_at'] as String),
        pdfVersion: (m['pdf_version'] as num?)?.toInt(),
      );

  final String id;
  final String leadId;
  final int version;
  final DateTime updatedAt;

  /// What SuryaX says of the plan: kwp, panels, panel, structure, fits, overhang, units, score.
  final Map<String, dynamic> summary;
  final String? updatedBy;
  final bool hasPdf;
  final DateTime? pdfAt;
  final int? pdfVersion;

  /// The plan changed after its PDF was shared.
  bool get pdfIsOlder => hasPdf && pdfVersion != null && pdfVersion! < version;
}

/// "4.96 kWp · 8 panels", or "Roof design" for a plan with no panels placed yet.
String roofDesignTitle(RoofPlan p) {
  final kwp = p.summary['kwp'];
  final panels = p.summary['panels'];
  final parts = <String>[
    if (kwp is num && kwp > 0) '${_plain(kwp)} kWp',
    if (panels is num && panels > 0) '${panels.toInt()} ${panels.toInt() == 1 ? 'panel' : 'panels'}',
  ];
  return parts.isEmpty ? 'Roof design' : parts.join(' · ');
}

/// The line under it: the PDF, who saved the plan last and when, and what needs a look.
String roofDesignLine(RoofPlan p, {String? by, int plans = 1, DateTime? now}) {
  final overhang = p.summary['overhang'];
  return [
    if (p.hasPdf) (p.pdfIsOlder ? 'Design PDF, of an earlier version' : 'Design PDF') else 'PDF not shared yet',
    [if (by != null && by.isNotEmpty) by, OfficeTime.dayAndTime(p.updatedAt, now: now)].join(', '),
    if (overhang is String && overhang.isNotEmpty) 'Overhang' else if (p.summary['fits'] == false) 'Does not fit',
    if (plans > 1) '$plans plans',
  ].join(' · ');
}

String _plain(num n) {
  final s = n.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '') : s;
}

/// The plans on a lead, the newest first. Live: a save from SuryaX on any phone shows at once. Empty when
/// there is no database (a test) or the lead is not the person's to see.
final roofPlansProvider = FutureProvider.autoDispose.family<List<RoofPlan>, String>((ref, leadId) async {
  watchLive(ref, {'roof_plans'}, where: (c) => c['lead_id'] == leadId);
  final SupabaseClient db;
  try {
    db = Supabase.instance.client;
  } catch (_) {
    return const <RoofPlan>[];
  }
  final rows = await db
      .from('roof_plans')
      .select('id, lead_id, version, summary, updated_by, updated_at, pdf_file, pdf_at, pdf_version')
      .eq('lead_id', leadId)
      .order('updated_at', ascending: false)
      .limit(6);
  return [for (final r in rows) RoofPlan.fromMap(r)];
});

/// SuryaX is a phone app: the button shows on Android, for whoever has Use SuryaX.
bool get _onPhone => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Opens the plan in SuryaX on this phone; with no plan yet, a new plan for the lead, its details filled in.
Future<void> openInSuryaX(BuildContext context, {required String leadId, String? planId}) async {
  final uri = Uri.parse(planId == null ? 'suryax://lead/$leadId' : 'suryax://plan/$planId');
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) leadToast(context, 'SuryaX did not open. Install its latest build on this phone.');
}

/// The Roof design of a lead as a section: its label and one row. It shows only when there is something to
/// show or to do (a plan on the lead, or SuryaX on this phone for this person); else it takes no room at all.
///
/// On the lead page it is the first section of Details. [surveyor] is the technical survey's screen: there
/// the plan is the work in hand, so SuryaX is the tinted button. [nameOf] gives a person's name from their id.
class RoofDesignSection extends ConsumerWidget {
  const RoofDesignSection({
    super.key,
    required this.leadId,
    this.customer,
    this.nameOf,
    this.surveyor = false,
    this.now,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
  });

  final String leadId;
  final String? customer;
  final String Function(String? id)? nameOf;
  final bool surveyor;
  final DateTime? now;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(roofPlansProvider(leadId)).valueOrNull ?? const <RoofPlan>[];
    final rights = ref.watch(myPersonRightsProvider).valueOrNull ?? const <String>{};
    final suryax = _onPhone && rights.contains('suryax.use');
    if (plans.isEmpty && !suryax) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const ArkaLabel('Roof design'),
      ArkaGroup(margin: margin, children: [
        RoofDesignCell(leadId: leadId, plans: plans, suryax: suryax, customer: customer, nameOf: nameOf, surveyor: surveyor, now: now),
      ]),
    ]);
  }
}

/// The row itself: the newest plan, its PDF (a tap), and SuryaX (the button).
class RoofDesignCell extends StatelessWidget {
  const RoofDesignCell({
    super.key,
    required this.leadId,
    required this.plans,
    required this.suryax,
    this.customer,
    this.nameOf,
    this.surveyor = false,
    this.now,
  });

  final String leadId;
  final List<RoofPlan> plans;

  /// SuryaX opens from here: this person has Use SuryaX, on a phone.
  final bool suryax;
  final String? customer;
  final String Function(String? id)? nameOf;
  final bool surveyor;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final plan = plans.isEmpty ? null : plans.first;
    final button = !suryax
        ? null
        : ArkaButton(
            plan == null ? 'New plan' : 'SuryaX',
            kind: surveyor ? ArkaButtonKind.tint : ArkaButtonKind.plain,
            small: true,
            onPressed: () => openInSuryaX(context, leadId: leadId, planId: plan?.id),
          );
    if (plan == null) {
      return ArkaCell(
        dense: true,
        leading: const ArkaTile(icon: ArkaIcons.solarOn, color: ArkaTileColor.green),
        title: 'No roof design yet',
        subtitle: 'Made in SuryaX at the site',
        trailing: button,
      );
    }
    final by = nameOf == null || plan.updatedBy == null ? null : nameOf!(plan.updatedBy);
    return ArkaCell(
      dense: true,
      leading: const ArkaTile(icon: ArkaIcons.solarOn, color: ArkaTileColor.green),
      title: roofDesignTitle(plan),
      subtitle: roofDesignLine(plan, by: by, plans: plans.length, now: now),
      trailing: button,
      chevron: plan.hasPdf && button == null,
      onTap: plan.hasPdf
          ? () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
                builder: (_) => RoofDesignPdfPage(plan: plan, customer: customer),
              ))
          : (suryax
              ? () => openInSuryaX(context, leadId: leadId, planId: plan.id)
              : () => leadToast(context, 'The design PDF is not shared yet. It is shared from SuryaX.')),
    );
  }
}

/// Why the PDF did not come, in plain words.
String roofPdfWords(Object error) {
  final code = error is FunctionException && error.details is Map ? '${(error.details as Map)['error']}' : '';
  return switch (code) {
    'no_pdf' => 'The PDF is no longer in Google Drive. Share it again from SuryaX.',
    'not_found' => 'This roof design is not yours to open.',
    'secrets_missing' || 'invalid_grant' || 'google_auth_failed' => 'Google Drive is not connected. Settings, Google Drive, has the steps.',
    _ => 'The PDF did not open. Check the network and try again.',
  };
}

/// The design PDF, opened in Arka: its pages one under the other, and Share.
class RoofDesignPdfPage extends StatefulWidget {
  const RoofDesignPdfPage({super.key, required this.plan, this.customer});

  final RoofPlan plan;
  final String? customer;

  @override
  State<RoofDesignPdfPage> createState() => _RoofDesignPdfPageState();
}

class _RoofDesignPdfPageState extends State<RoofDesignPdfPage> {
  late final Future<({Uint8List pdf, List<Uint8List> pages})> _load = _fetch();
  Uint8List? _pdf;
  bool _sharing = false;

  String get _fileName {
    final who = (widget.customer ?? '').replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim().replaceAll(RegExp(r'\s+'), '-');
    return '${who.isEmpty ? 'Roof' : who}-roof-design.pdf';
  }

  Future<({Uint8List pdf, List<Uint8List> pages})> _fetch() async {
    final res = await Supabase.instance.client.functions.invoke('drive', body: {'action': 'roof_pdf_get', 'plan': widget.plan.id});
    final data = res.data;
    final Uint8List pdf;
    if (data is Uint8List) {
      pdf = data;
    } else if (data is List<int>) {
      pdf = Uint8List.fromList(data);
    } else {
      throw StateError('not a file');
    }
    final pages = <Uint8List>[];
    await for (final page in Printing.raster(pdf, dpi: 110)) {
      pages.add(await page.toPng());
    }
    if (mounted) setState(() => _pdf = pdf);
    return (pdf: pdf, pages: pages);
  }

  Future<void> _share() async {
    final pdf = _pdf;
    if (pdf == null || _sharing) return;
    setState(() => _sharing = true);
    try {
      if (!kIsWeb && Platform.isAndroid) {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$_fileName');
        await file.writeAsBytes(pdf, flush: true);
        await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf', name: _fileName)]);
      } else {
        Directory? dir;
        try {
          dir = await getDownloadsDirectory();
        } catch (_) {
          dir = null;
        }
        dir ??= await getApplicationDocumentsDirectory();
        final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
        await file.writeAsBytes(pdf, flush: true);
        try {
          await launchUrl(Uri.file(file.path));
        } catch (_) {
          // the path is in the words below
        }
        if (mounted) leadToast(context, 'Saved: ${file.path}');
      }
    } catch (_) {
      if (mounted) leadToast(context, 'The PDF could not be shared from this device.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    return ArkaPage.fill(
      navBar: ArkaNavBar(
        back: 'Back',
        title: 'Roof design',
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          if (_pdf != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ArkaButton(_sharing ? 'Sharing' : 'Share', kind: ArkaButtonKind.plain, small: true, onPressed: _sharing ? null : _share),
            ),
        ],
      ),
      body: FutureBuilder<({Uint8List pdf, List<Uint8List> pages})>(
        future: _load,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(roofPdfWords(snap.error!), style: ArkaType.sub, textAlign: TextAlign.center)));
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final pages = snap.data!.pages;
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            itemCount: pages.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
                  child: Text(
                    [roofDesignTitle(p), if (p.pdfIsOlder) 'the plan changed after this PDF was shared' else if (p.pdfAt != null) 'shared ${OfficeTime.dayAndTime(p.pdfAt!)}'].join(' · '),
                    style: ArkaType.caption,
                  ),
                );
              }
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: InteractiveViewer(maxScale: 5, child: Image.memory(pages[i - 1], fit: BoxFit.fitWidth, gaplessPlayback: true)),
              );
            },
          );
        },
      ),
    );
  }
}
