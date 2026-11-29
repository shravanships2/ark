import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_page_parts.dart';
import 'leads_queue_words.dart';

/// Build 16 (D1, docs/leads-visits-quotes.md, section 2): the lead rating, Hot, Warm or Cold, worked out by the
/// database from fit, timing and contact. A lead nobody has talked to has none; Not a fit is the grey one.

/// The rating's word.
String? ratingWord(String? rating) => switch (rating) {
      'hot' => 'Hot',
      'warm' => 'Warm',
      'cold' => 'Cold',
      'not_fit' => 'Not a fit',
      _ => null,
    };

/// The 3D picture beside the word: a flame, the sun, a snow ball.
String? ratingPicture(String? rating) => switch (rating) {
      'hot' => 'flame',
      'warm' => 'sun',
      'cold' => 'snow',
      _ => null,
    };

/// When the last real conversation was: "Spoke today", "Spoke yesterday", "Last spoke Mon", "Last spoke 28 Oct".
String spokeWords(DateTime talk, DateTime now) {
  final day = dayWord(talk, now);
  return day == 'today' || day == 'yesterday' ? 'Spoke $day' : 'Last spoke $day';
}

/// What the rating asks while the fit is not known, by key.
String askWords(String key) => switch (key) {
      'own_house' => 'own house?',
      'monthly_bill' => 'the monthly bill?',
      'decides_by' => 'when they decide?',
      _ => key.replaceAll('_', ' '),
    };

/// The rating where the lead score used to be: the picture beside the word. Not a fit is a quiet tag; a lead
/// nobody has talked to shows [emptyWords] (nothing by default). On a database from before Build 16
/// ([hasRating] false) it falls back to the score's dots.
class LeadScoreMark extends StatelessWidget {
  const LeadScoreMark({super.key, required this.hasRating, required this.rating, required this.dots, this.size = 18, this.emptyWords, this.compact = false});

  final bool hasRating;
  final String? rating;
  final int dots;
  final double size;
  final String? emptyWords;

  /// Build 19 (solution, section 23): on a list row, the picture only; the word is on the lead page.
  final bool compact;

  /// Whether the mark draws anything without [emptyWords]: the dots before Build 16, or a rating.
  static bool shows({required bool hasRating, required String? rating}) => !hasRating || ratingWord(rating) != null;

  @override
  Widget build(BuildContext context) {
    if (!hasRating) return ArkaDots(dots);
    final word = ratingWord(rating);
    if (word == null) {
      return emptyWords == null ? const SizedBox.shrink() : Text(emptyWords!, style: ArkaType.sub.copyWith(color: ArkaColors.ink3));
    }
    if (rating == 'not_fit') return ArkaTag(word, status: ArkaStatus.wait, small: true);
    return Semantics(
      label: 'Rated $word',
      excludeSemantics: true,
      child: compact
          ? ArkaPicture(ratingPicture(rating)!, size: size)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              ArkaPicture(ratingPicture(rating)!, size: size),
              const SizedBox(width: 3),
              Text(word, style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600, color: ArkaColors.ink2)),
            ]),
    );
  }
}

/// "Why Hot": the reasons, the risks under them (shown, never counted) and, while the fit is not known, what
/// to ask. On the lead page under the stage card; nothing on a database from before Build 16 or for a lead
/// nobody has talked to.
class RatingCard extends StatelessWidget {
  const RatingCard(this.v, {super.key, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final word = ratingWord(lead.rating);
    if (!lead.hasRating || word == null || lead.rating == 'not_fit') return const SizedBox.shrink();
    if (lead.ratingWhy.isEmpty && lead.ratingRisks.isEmpty && lead.ratingAsk.isEmpty) return const SizedBox.shrink();
    Widget line(Widget mark, String text, {bool strong = false}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 22, height: 20, child: Center(child: mark)),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: ArkaType.body.copyWith(fontSize: 14, fontWeight: strong ? FontWeight.w600 : FontWeight.w400))),
          ]),
        );
    // a tick for what speaks for the lead; a quiet dot for why it is Cold
    final tick = lead.rating == 'cold'
        ? Container(width: 6, height: 6, decoration: const BoxDecoration(color: ArkaColors.ink3, shape: BoxShape.circle))
        : const Icon(ArkaIcons.check, size: 16, color: ArkaColors.ok);
    final talk = lead.lastTalkAt;
    final children = <Widget>[
      Row(children: [
        ArkaPicture(ratingPicture(lead.rating)!, size: 22),
        const SizedBox(width: 6),
        ArkaEyebrow('Why $word'),
      ]),
      for (final w in lead.ratingWhy) line(tick, w),
      if (talk != null) line(tick, spokeWords(talk, v.now)),
      for (final r in lead.ratingRisks) line(const ArkaPicture('note', size: 18), 'Risk: $r'),
      if (lead.ratingAsk.isNotEmpty)
        line(const ArkaPicture('help', size: 18), 'Still to ask: ${lead.ratingAsk.map(askWords).join(', ')}', strong: true),
    ];
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
    if (wide) return ArkaWinCard(children: [body]);
    return Padding(padding: const EdgeInsets.only(top: 12), child: ArkaCard(child: body));
  }
}
