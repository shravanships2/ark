import 'package:flutter/widgets.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_rules.dart';
import 'leads_models.dart';

/// The icons of the lead page boards that ArkaIcons does not name yet (the same Lucide set), in one place
/// so a screen never picks its own. Everything else comes from ArkaIcons.
class LeadIcons {
  LeadIcons._();

  static const IconData callMissed = LucideIcons.phoneMissed;
  static const IconData callIncoming = LucideIcons.phoneIncoming;
  static const IconData office = LucideIcons.doorOpen;
  static const IconData note = LucideIcons.stickyNote;
  static const IconData help = LucideIcons.headphones;
  static const IconData won = LucideIcons.trophy;
  static const IconData stage = LucideIcons.flag;
  static const IconData log = LucideIcons.messageSquarePlus;
  static const IconData bookVisit = LucideIcons.calendarPlus;
  static const IconData survey = LucideIcons.ruler;
  static const IconData win = LucideIcons.star;
  static const IconData source = LucideIcons.tag;
  static const IconData history = LucideIcons.history;
  static const IconData copy = LucideIcons.copy;
  static const IconData house = LucideIcons.home;
  static const IconData remind = LucideIcons.bellRing;
  static const IconData contacts = LucideIcons.users;

  // Build 15
  static const IconData wrench = LucideIcons.wrench;
  static const IconData attach = LucideIcons.paperclip;
  static const IconData share = LucideIcons.share2;
  static const IconData open = LucideIcons.externalLink;
  static const IconData message = LucideIcons.messageSquare;
  static const IconData landmark = LucideIcons.flag;
  static const IconData bestTime = LucideIcons.clock;
}

/// The icon of each group of survey photos (SiteSurvey board).
IconData surveyGroupIcon(String group) => switch (group) {
      'house_front' => ArkaIcons.home,
      'roof_corners' => ArkaIcons.gallery,
      'shade_objects' => LucideIcons.sun,
      'meter_bill' => ArkaIcons.netMeter,
      'board_inverter' => ArkaIcons.discom,
      _ => ArkaIcons.salesTeam,
    };

/// The icon tile of a kind of thing, the same everywhere (docs/build-14.md, 6.6): a connected call green, a
/// call that did not connect grey with the missed arrow, WhatsApp teal, a visit or survey blue (house), an
/// office visit blue (door), a quote indigo, money gold, a note mint, a hand-off orange, help blue, a stage or
/// Won gold, a new lead yellow.
class LeadTile {
  const LeadTile(this.icon, this.color);

  final IconData icon;
  final ArkaTileColor color;

  Widget build({bool large = false}) => ArkaTile(icon: icon, color: color, large: large);

  /// The tile of a next action type.
  static LeadTile action(String type) => switch (type) {
        'call' => const LeadTile(ArkaIcons.call, ArkaTileColor.green),
        'whatsapp' => const LeadTile(ArkaIcons.whatsapp, ArkaTileColor.teal),
        'site_visit' => const LeadTile(LeadIcons.house, ArkaTileColor.blue),
        'office_meeting' => const LeadTile(LeadIcons.office, ArkaTileColor.blue),
        'quote' => const LeadTile(ArkaIcons.quotes, ArkaTileColor.indigo),
        'nurture' => const LeadTile(ArkaIcons.clock, ArkaTileColor.soft),
        'lost' => const LeadTile(ArkaIcons.close, ArkaTileColor.red),
        'disqualified' => const LeadTile(ArkaIcons.close, ArkaTileColor.gray),
        'won' => const LeadTile(LeadIcons.won, ArkaTileColor.yellow),
        'collect_booking' => const LeadTile(ArkaIcons.rupee, ArkaTileColor.yellow),
        _ => const LeadTile(ArkaIcons.check, ArkaTileColor.gray),
      };

  /// The tile of a line of the activity.
  static LeadTile line(TimelineLine l) {
    switch (l.kind) {
      case 'call':
        if (l.result == 'missed') return const LeadTile(LeadIcons.callMissed, ArkaTileColor.red);
        if (isTry(l) || l.result == 'wrong_number') return const LeadTile(LeadIcons.callMissed, ArkaTileColor.softGray);
        if (l.detail['whatsapp'] == true || l.detail['kind'] == 'whatsapp_call') return const LeadTile(ArkaIcons.call, ArkaTileColor.teal);
        return const LeadTile(ArkaIcons.call, ArkaTileColor.green);
      case 'whatsapp':
        return const LeadTile(ArkaIcons.whatsapp, ArkaTileColor.teal);
      case 'visit':
      case 'survey':
        return const LeadTile(LeadIcons.house, ArkaTileColor.blue);
      case 'office_visit':
        return const LeadTile(LeadIcons.office, ArkaTileColor.blue);
      case 'site_check':
        return const LeadTile(ArkaIcons.build, ArkaTileColor.blue);
      case 'quote':
        return const LeadTile(ArkaIcons.quotes, ArkaTileColor.indigo);
      case 'payment':
        return const LeadTile(ArkaIcons.rupee, ArkaTileColor.yellow);
      case 'note':
        return const LeadTile(LeadIcons.note, ArkaTileColor.soft);
      case 'assigned':
        return const LeadTile(ArkaIcons.handOver, ArkaTileColor.orange);
      case 'help':
        return const LeadTile(LeadIcons.help, ArkaTileColor.blue);
      // Build 20 (section 25): the feedback call after a visit, and the CEO's decision on a disputed visit
      case 'feedback':
        return switch (l.result) {
          'went_well' => const LeadTile(ArkaIcons.check, ArkaTileColor.green),
          'concern' => const LeadTile(ArkaIcons.warning, ArkaTileColor.yellow),
          'not_happened' => const LeadTile(ArkaIcons.close, ArkaTileColor.red),
          _ => const LeadTile(LeadIcons.callMissed, ArkaTileColor.softGray),
        };
      case 'stage':
        return const LeadTile(LeadIcons.stage, ArkaTileColor.yellow);
      case 'won':
        return const LeadTile(LeadIcons.won, ArkaTileColor.yellow);
      case 'created':
      case 'enquiry':
        return const LeadTile(ArkaIcons.addPerson, ArkaTileColor.yellow);
      case 'reminder':
        return const LeadTile(LeadIcons.remind, ArkaTileColor.softGold);
      case 'next_action':
        return const LeadTile(ArkaIcons.visits, ArkaTileColor.softGray);
      case 'status':
        return const LeadTile(LeadIcons.stage, ArkaTileColor.softGray);
      default:
        return const LeadTile(ArkaIcons.edit, ArkaTileColor.softGray);
    }
  }
}

/// The stage icons of the lead's six stages, New to Won.
Widget leadStageIcon(String stage, {double size = 17}) => Icon(
      switch (stage) {
        'new' => ArkaIcons.addPerson,
        'contacted' => ArkaIcons.call,
        'survey_booked' => ArkaIcons.calendarCheck,
        'survey_done' => LeadIcons.survey,
        'quote_sent' => ArkaIcons.quotes,
        _ => LeadIcons.won,
      },
      size: size,
    );
