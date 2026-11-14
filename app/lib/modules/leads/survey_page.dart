import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_icons.dart';
import 'lead_sheets.dart';
import 'lead_widgets.dart' show FormWidth;
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_words.dart';

/// Where a survey photo goes: `<lead id>/survey/<group>-<millis>.jpg` in lead-files.
String surveyPhotoPath(String leadId, String group) => '$leadId/survey/${photoName(group)}';

/// Record the survey of a visit (SiteSurvey and AfterSurvey boards, the photos and "How did it go?"): the
/// six groups of photos, each one taken (a file on a PC) and kept in lead-files under `<lead id>/survey/`
/// as it is taken, then the result, how keen the customer is, the notes and who makes the quote. Save
/// calls survey_record with the photos' paths in `photos`, by group; the lead moves to Survey done. Pops
/// with the words to show.
class SurveyPage extends ConsumerStatefulWidget {
  const SurveyPage({super.key, required this.page, required this.visit});

  final LeadPage page;
  final VisitBooking visit;

  @override
  ConsumerState<SurveyPage> createState() => _SurveyPageState();
}

class _SurveyPageState extends ConsumerState<SurveyPage> {
  final Map<String, List<String>> _photos = {};
  String? _taking;
  String _result = 'feasible';
  String _keen = 'warm';
  String _quoteBy = 'me';
  final _notes = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  int get _count => _photos.values.fold(0, (n, l) => n + l.length);

  int get _groupsLeft => [for (final g in LeadWords.surveyGroups) if ((_photos[g]?.length ?? 0) < (LeadWords.surveyGroupWants[g] ?? 1)) g].length;

  Future<void> _take(String group) async {
    if (_taking != null) return;
    setState(() {
      _taking = group;
      _error = null;
    });
    try {
      final jpeg = await pickPhoto(camera: canTakePhoto);
      if (jpeg == null) return;
      final stored = await uploadPhoto(bucket: 'lead-files', path: surveyPhotoPath(widget.page.lead.id, group), jpeg: jpeg);
      if (mounted) setState(() => _photos.putIfAbsent(group, () => []).add(stored.path));
    } on FormatException {
      if (mounted) setState(() => _error = 'That file is not a photo.');
    } catch (e) {
      if (mounted) setState(() => _error = 'The photo did not upload. ${LeadsRepository.explain(e)}');
    } finally {
      if (mounted) setState(() => _taking = null);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final notes = _notes.text.trim();
      await repo.recordSurvey(
        widget.visit.id,
        {
          'result': _result,
          'keen': _keen,
          if (notes.isNotEmpty) 'notes': notes,
          'photos': {for (final e in _photos.entries) if (e.value.isNotEmpty) e.key: e.value},
        },
        quoteBy: _quoteBy,
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop([
        'Survey saved with $_count ${_count == 1 ? 'photo' : 'photos'}.',
        if (_quoteBy == 'me') 'The quote task is yours.',
        if (_quoteBy == 'office') 'The quote task is with the office queue.',
      ].join(' '));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final left = _groupsLeft;
    final groups = LeadWords.surveyGroups;
    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Survey', style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
          Text('${lead.name}${(lead.area ?? '').isEmpty ? '' : ' · ${lead.area}'} · the photos, then how it went', style: ArkaType.sub),
        ]),
      ),
      const ArkaNote(
        icon: ArkaIcons.camera,
        text: 'Six groups. Each photo is kept on the lead as it is taken, with the time. The customer is never asked for site photos.',
      ),
      ArkaLabel('Photos', trailing: Text(left == 0 ? 'All groups in · $_count' : '$left ${left == 1 ? 'group' : 'groups'} left · $_count', style: ArkaType.caption)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          for (var i = 0; i < groups.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _groupCard(groups[i])),
                const SizedBox(width: 10),
                Expanded(child: i + 1 < groups.length ? _groupCard(groups[i + 1]) : const SizedBox.shrink()),
              ]),
            ),
          ],
        ]),
      ),
      const ArkaLabel('How did it go?'),
      ArkaSegmented<String>(
        items: [for (final e in LeadWords.surveyResults.entries) ArkaSegment(e.key, e.value)],
        selected: _result,
        onSelect: (r) => setState(() {
          _result = r;
          if (r == 'not_feasible') _quoteBy = 'none';
        }),
      ),
      const ArkaLabel('How keen'),
      ArkaSegmented<String>(
        items: [for (final e in LeadWords.keen.entries) ArkaSegment(e.key, e.value)],
        selected: _keen,
        onSelect: (k) => setState(() => _keen = k),
      ),
      const ArkaLabel('Notes from the visit'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaTextArea(hint: 'The roof, what they want, who decides', controller: _notes, lines: 3),
      ),
      const ArkaLabel('Who makes the quote'),
      ArkaSegmented<String>(
        items: [for (final e in LeadWords.quoteBy.entries) ArkaSegment(e.key, e.value)],
        selected: _quoteBy,
        onSelect: (q) => setState(() => _quoteBy = q),
      ),
      const ArkaCaption('Me: the quote task is yours, with Make the quote. Office queue: anyone in the office takes it. No quote: for Not feasible or Cold.'),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save the survey', block: true, onPressed: _busy || _taking != null ? null : _save),
      ),
    ];
    return ArkaPage(
      navBar: ArkaNavBar(back: lead.firstName, title: 'Survey'),
      children: [FormWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
    );
  }

  Widget _groupCard(String group) {
    final have = _photos[group]?.length ?? 0;
    final wants = LeadWords.surveyGroupWants[group] ?? 1;
    final full = have >= wants;
    final taking = _taking == group;
    return Material(
      color: ArkaColors.card,
      borderRadius: BorderRadius.circular(ArkaRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _taking == null ? () => _take(group) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              ArkaTile(icon: surveyGroupIcon(group), color: full ? ArkaTileColor.green : (have > 0 ? ArkaTileColor.yellow : ArkaTileColor.gray), large: true),
              const Spacer(),
              ArkaCheck(state: full ? ArkaCheckState.done : ArkaCheckState.open),
            ]),
            const SizedBox(height: 10),
            Text(LeadWords.surveyGroupNames[group] ?? group, style: ArkaType.titleBold.copyWith(fontSize: 15, height: 20 / 15)),
            Text(LeadWords.surveyGroupLines[group] ?? '', style: leadSub),
            const Spacer(),
            const SizedBox(height: 8),
            Text(
              taking ? 'Uploading' : (have == 0 ? 'Tap to take · 0 of $wants' : '$have of $wants'),
              style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600, color: full ? ArkaColors.ok : (have > 0 ? ArkaColors.cust : ArkaColors.ink3)),
            ),
          ]),
        ),
      ),
    );
  }
}

// ====================================================================== the survey photos, shown

/// The survey's photos by group, in a sheet: each a small picture that opens large.
Future<void> showSurveyPhotos(BuildContext context, SurveyFacts survey, {required String name}) => showLeadSheet<void>(
      context,
      builder: (_) => SurveyPhotosSheet(survey: survey, name: name),
    );

class SurveyPhotosSheet extends ConsumerWidget {
  const SurveyPhotosSheet({super.key, required this.survey, required this.name});

  final SurveyFacts survey;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paths = survey.photoPaths;
    final links = ref.watch(leadFileLinksProvider(paths.join('\n'))).valueOrNull ?? const <String, String>{};
    final groups = [
      for (final g in LeadWords.surveyGroups)
        if (survey.photos.containsKey(g)) g,
      for (final g in survey.photos.keys)
        if (!LeadWords.surveyGroups.contains(g)) g,
    ];
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Survey photos', line: '$name · ${paths.length} ${paths.length == 1 ? 'photo' : 'photos'}'),
      if (paths.isEmpty) const ArkaCaption('The survey has no photos kept in Arka. Photos taken from Build 15 on show here.'),
      for (final g in groups) ...[
        ArkaLabel(LeadWords.surveyGroupNames[g] ?? LeadWords.plain(g)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in survey.photos[g]!) LeadPhotoThumb(url: links[p], onTap: links[p] == null ? null : () => showLeadPhoto(context, links[p]!)),
          ]),
        ),
      ],
    ]);
  }
}

/// A small picture from lead-files: the photo once its link is in, a gray square with a camera before.
class LeadPhotoThumb extends StatelessWidget {
  const LeadPhotoThumb({super.key, required this.url, this.onTap, this.size = 96});

  final String? url;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final empty = Container(
      width: size,
      height: size,
      color: ArkaColors.card,
      alignment: Alignment.center,
      child: const Icon(ArkaIcons.camera, size: 22, color: ArkaColors.ink3),
    );
    final u = url;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ArkaRadius.panel),
        child: u == null ? empty : Image.network(u, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => empty),
      ),
    );
  }
}

/// One photo, large, over the page.
Future<void> showLeadPhoto(BuildContext context, String url) => showDialog<void>(
      context: context,
      builder: (dialog) => GestureDetector(
        onTap: () => Navigator.pop(dialog),
        child: Center(child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain))),
      ),
    );
