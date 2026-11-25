import 'package:flutter/material.dart';

/// The Arka look: the same tokens as the design canvas (design/css/arka-ui.css). Every colour the
/// components use is named here, so a screen never carries a hex value of its own.
/// The new look (approved 23 Nov 2026, applied in Build 16, B2): ground #F4F5F2, ink #14201A, quiet text
/// #5E6A62, one green #1F6B3A for the main button and links; every other colour is a status, with words.
class ArkaColors {
  // :root
  static const bg = Color(0xFFF4F5F2);
  static const card = Color(0xFFFFFFFF);
  static const ink = Color(0xFF14201A);
  static const ink2 = Color(0xFF5E6A62);
  static const ink3 = Color(0xFF8D978F);
  static const sep = Color(0xFFE2E5DF);
  static const sep2 = Color(0xFFEEF0EC);
  static const tint = Color(0xFF1F6B3A);
  static const tintDark = Color(0xFF17542D);
  static const mint = Color(0xFFE5F0E8);
  static const mint2 = Color(0xFFF0F6F1);
  static const gold = Color(0xFFF9B233);
  static const goldSoft = Color(0xFFFFF4DB);
  static const goldInk = Color(0xFF7A4B00);

  // the five status colours, always with words
  static const ok = Color(0xFF1B6B38);
  static const okBg = Color(0xFFE4F1E8);
  static const late = Color(0xFFB42318);
  static const lateBg = Color(0xFFFDECEA);
  static const out = Color(0xFF1E4FA8);
  static const outBg = Color(0xFFE8EFFC);
  static const cust = Color(0xFF8A5300);
  static const custBg = Color(0xFFFDF1DC);
  static const wait = Color(0xFF48524B);
  static const waitBg = Color(0xFFECEEEA);

  // text on the soft backgrounds (.nt.gold, .nt.mint, .nt.blue, .nt.red, .kp .k.red span)
  static const onGoldSoft = Color(0xFF5C3B00);
  static const onMint = Color(0xFF1E4D22);
  static const onOutBg = Color(0xFF123F78);
  static const onLateBg = Color(0xFF8E1F18);

  // icon tiles (.it)
  static const tileGreen = Color(0xFF1F6B3A);
  static const tileBlue = Color(0xFF2F7BEA);
  static const tileOrange = Color(0xFFEF8D2F);
  static const tileRed = Color(0xFFE5484D);
  static const tileYellow = Color(0xFFE5A11A);
  static const tileGray = Color(0xFF8E8E93);
  static const tileTeal = Color(0xFF12999A);
  static const tilePurple = Color(0xFF7A5AF0);
  static const tilePink = Color(0xFFE0457B);
  static const tileIndigo = Color(0xFF4F5BD5);

  // avatars (.av)
  static const avatarBg = Color(0xFFE2EEE5);
  static const avatarYellowBg = Color(0xFFFFF0CF);
  static const avatarYellowFg = Color(0xFF7A4B00);
  static const avatarBlueBg = Color(0xFFE2EBFA);
  static const avatarBlueFg = Color(0xFF1D4C8C);
  static const avatarRedBg = Color(0xFFFBE3E1);
  static const avatarRedFg = Color(0xFF8E2A1D);
  static const avatarGrayBg = Color(0xFFE8EBE6);
  static const avatarGrayFg = Color(0xFF3A3A3C);
  static const avatarPurpleBg = Color(0xFFECE8FB);
  static const avatarPurpleFg = Color(0xFF4A3A9C);

  // controls
  static const chevron = Color(0xFFC4CAC5);
  static const control = Color(0xFFE8EBE5); // .seg, .sf, .search, .pr
  static const grayButton = Color(0xFFE8EBE5); // .bt.gy, .cb.gray, .bt.dis, .col
  static const disabledText = Color(0xFFA1A1A6);
  static const placeholder = Color(0xFFB8B8BE);
  static const muted = Color(0xFF8D978F); // tab labels, search hint
  static const grab = Color(0xFFC4CAC5);
  static const checkBorder = Color(0xFFC4CAC5);
  static const dotOff = Color(0xFFD6DBD5);
  static const ladderLine = Color(0xFFE2E5DF);
  static const goldChevron = Color(0xFFC9A24A);

  // stepper (.stp .si)
  static const stepLine = Color(0xFFE2E5DF);
  static const stepBg = Color(0xFFECEEEA);
  static const stepFg = Color(0xFFA3A3A8);
  static const stepPendRing = Color(0xFFC9C9CF);
  static const stepLateRing = Color(0xFFF2A29C);

  // frames
  static const tabBar = Color(0xF5F8F9F6); // rgba(249,249,251,.96)
  static const tabBorder = Color(0x1A000000); // rgba(0,0,0,.10)
  static const sidebar = Color(0xFFF7F8F5);
  static const sidebarLine = Color(0xFFE2E5DF);
  static const sidebarOn = Color(0x1F1F6B3A); // rgba(46,125,50,.12)
  static const scrim = Color(0x57000000); // rgba(0,0,0,.34)

  // Windows tables and boards
  static const tableHead = Color(0xFFF9FAF8);
  static const attentionRow = Color(0xFFFFFBF0);
  static const column = Color(0xFFE8EBE5);
}

/// Corner radii, as the canvas draws them.
class ArkaRadius {
  static const card = 16.0; // the new look (23 Nov): cards 14 to 16, a hairline, no shadow
  static const panel = 14.0; // --r2: .nt, .bt, .qa, .col, .dtf
  static const widget = 16.0; // .w, .kp .k, .wc, .tw
  static const button = 14.0;
  static const tile = 9.0; // .it
  static const tileLarge = 11.0; // .it.lg
  static const segmented = 10.0;
  static const search = 11.0; // .sf
  static const winSearch = 10.0; // .search
  static const input = 12.0; // .inp
  static const sheet = 24.0;
  static const boardCard = 12.0; // .kc
  static const kind = 5.0; // .kd
}
