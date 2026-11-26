import 'dart:math' as math;

/// The figures of a home quote, by Quote Maker v2.11's own rules (reference/quote-maker, src/shared/compute.js;
/// rules and calculations by Shravan Chaudhary, used with his licence): the units a roof makes month by month on the
/// Agra pattern (Global Solar Atlas, TOPCon at about 15 degrees), the customer's bill worked out slab by slab on the
/// UPERC domestic tariff (LMV-1, urban) before and after solar, with net metering (extra units banked from April to
/// March, what is left on 31 March paid at Rs 2 a unit), the PM Surya Ghar and Uttar Pradesh subsidy, the payback,
/// and the payments. Estimates, not guarantees, as the PDF says.
class QuoteEngine {
  static const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

  /// Units a kWp makes in a day, January to December, in Agra (Quote Maker's pattern).
  static const agraProfile = [3.14, 4.52, 5.18, 5.32, 4.89, 4.35, 3.73, 3.85, 4.25, 4.34, 3.61, 3.28];

  /// April to March, the year net metering settles in.
  static const fyOrder = [3, 4, 5, 6, 7, 8, 9, 10, 11, 0, 1, 2];

  /// UPERC domestic (LMV-1, urban), unchanged for 2026-27: the slab tops are cumulative units.
  static const slabs = <(double?, double)>[(150, 5.5), (300, 6.0), (null, 6.5)];
  static const fixedPerKw = 110.0;
  static const dutyPct = 5.0;
  static const surplusRate = 2.0;
  static const tariffResidential = 7.5;

  /// Units a kWp makes a day, month by month, scaled so the year comes to [perKwpYear].
  static List<double> perKwp(int perKwpYear) {
    var raw = 0.0;
    for (var i = 0; i < 12; i++) {
      raw += agraProfile[i] * days[i];
    }
    return [for (var i = 0; i < 12; i++) agraProfile[i] * perKwpYear / raw];
  }

  static double energyCharge(double units) {
    var left = math.max(0.0, units), prev = 0.0, amount = 0.0;
    for (var i = 0; i < slabs.length && left > 0; i++) {
      final (upto, rate) = slabs[i];
      final cap = upto == null || upto <= prev || i == slabs.length - 1 ? double.infinity : upto - prev;
      final u = math.min(left, cap);
      amount += u * rate;
      left -= u;
      if (cap != double.infinity) prev = upto!;
    }
    return amount;
  }

  /// One month's bill for [units] on a connection of [load] kW: energy, the fixed charge, the duty.
  static double monthBill(double units, double load) {
    final charges = math.max(energyCharge(units) + fixedPerKw * load, 0.0);
    return charges * (1 + dutyPct / 100);
  }

  /// The units a month that make this bill, when only the rupees are known.
  static double unitsFromBill(double amount, double load) {
    if (!(amount > monthBill(0, load) + 1)) return 0;
    var lo = 0.0, hi = 100.0;
    while (monthBill(hi, load) < amount && hi < 1e7) {
      hi *= 2;
    }
    for (var i = 0; i < 60; i++) {
      final mid = (lo + hi) / 2;
      if (monthBill(mid, load) < amount) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// PM Surya Ghar and Uttar Pradesh, by the system's size (Quote Maker's slabs, amounts from Settings).
  static ({int central, int state}) subsidy(double kw, {Map<String, int> amounts = const {}}) {
    int a(String k, int d) => amounts[k] ?? d;
    if (kw >= 3) return (central: a('central_3kw', 78000), state: a('state_2kw', 30000));
    if (kw >= 2) return (central: a('central_2kw', 60000), state: a('state_2kw', 30000));
    if (kw >= 1) return (central: a('central_1kw', 30000), state: a('state_1kw', 15000));
    return (central: 0, state: 0);
  }

  /// The listed size whose year of units comes closest to the customer's year; going over counts double,
  /// since extra units earn only the surplus rate.
  static double? suggestSize(double unitsMonth, List<double> sizes, {int perKwpYear = 1533}) {
    final list = [for (final s in sizes) if (s > 0) s]..sort();
    if (unitsMonth <= 0 || list.isEmpty) return null;
    double cov(double k) => k * perKwpYear / (unitsMonth * 12);
    double score(double k) {
      final c = cov(k);
      return c <= 1 ? 1 - c : 2 * (c - 1);
    }

    return list.reduce((best, k) => score(k) < score(best) ? k : best);
  }

  /// Everything the PDF prints about the money and the units.
  static QuoteFigures work({
    required int panels,
    required int panelWatt,
    required double systemKw,
    required double price,
    double discount = 0,
    double? monthlyUnits,
    double? monthlyBill,
    double? sanctionedKw,
    double? inverterKw,
    bool subsidyOn = true,
    int? subsidyCentral,
    int? subsidyState,
    Map<String, int> subsidyAmounts = const {},
    int perKwpYear = 1533,
    List<int> payments = const [35, 50, 15],
    bool loan = false,
    List<int> loanSplit = const [70, 30],
  }) {
    final kwp = panels * panelWatt / 1000;
    final perkwp = perKwp(perKwpYear);
    final gen = [for (var m = 0; m < 12; m++) kwp * perkwp[m] * days[m]];
    final yearUnits = gen.fold<double>(0, (t, x) => t + x);

    final double loadNow = (sanctionedKw ?? 0) > 0 ? sanctionedKw! : math.max(1.0, systemKw.ceilToDouble());
    final enhance = inverterKw != null && sanctionedKw != null && sanctionedKw > 0 && inverterKw > sanctionedKw;
    final double loadAfter = enhance ? math.max(loadNow, inverterKw!.ceilToDouble()) : loadNow;

    var units = (monthlyUnits ?? 0).toDouble();
    if (units <= 0 && (monthlyBill ?? 0) > 0) {
      units = math.max(10, (unitsFromBill(monthlyBill!, loadNow) / 10).round() * 10.0);
    }
    var saveYear = 0.0, beforeYear = 0.0, afterYear = 0.0, buyYear = 0.0, surplus = 0.0;
    final billOn = units > 0 && kwp > 0;
    if (billOn) {
      var bank = 0.0;
      for (final m in fyOrder) {
        final g = gen[m];
        double buy;
        if (units >= g) {
          final used = math.min(bank, units - g);
          bank -= used;
          buy = units - g - used;
        } else {
          bank += g - units;
          buy = 0;
        }
        buyYear += buy;
        beforeYear += monthBill(units, loadNow);
        afterYear += monthBill(buy, loadAfter);
      }
      surplus = bank;
      saveYear = beforeYear - afterYear + surplus * surplusRate;
    } else {
      saveYear = yearUnits * tariffResidential;
    }

    final pay = price - discount;
    var central = 0, state = 0;
    if (subsidyOn) {
      if (subsidyCentral != null || subsidyState != null) {
        central = subsidyCentral ?? 0;
        state = subsidyState ?? 0;
      } else {
        final s = subsidy(systemKw, amounts: subsidyAmounts);
        central = s.central;
        state = s.state;
      }
    }
    final net = pay - central - state;
    final payback = saveYear > 0 ? net / saveYear : 0.0;

    final steps = <({String key, int pct, double amount})>[];
    if (loan) {
      final bank = (pay * loanSplit[0] / 100).roundToDouble();
      steps.add((key: 'bank', pct: loanSplit[0], amount: bank));
      steps.add((key: 'own', pct: loanSplit[1], amount: pay - bank));
    } else {
      final b1 = (pay * payments[0] / 100).roundToDouble(), b2 = (pay * payments[1] / 100).roundToDouble();
      steps.add((key: 'booking', pct: payments[0], amount: b1));
      steps.add((key: 'dispatch', pct: payments[1], amount: b2));
      steps.add((key: 'after', pct: payments[2], amount: pay - b1 - b2));
    }
    return QuoteFigures(
      kwp: kwp,
      monthUnits: gen,
      yearUnits: yearUnits,
      dayUnits: yearUnits / 365,
      useMonth: units,
      billOn: billOn,
      billBefore: billOn ? beforeYear / 12 : (monthlyBill ?? 0).toDouble(),
      billAfter: billOn ? ((afterYear / 12) / 10).round() * 10.0 : 0,
      buyYear: buyYear,
      surplusUnits: surplus,
      saveYear: saveYear,
      saveMonth: (saveYear / 12 / 10).round() * 10.0,
      price: price,
      discount: discount,
      pay: pay,
      central: central,
      state: state,
      net: net,
      payback: payback,
      steps: steps,
      loadNow: loadNow,
      loadAfter: loadAfter,
      loadEnhancement: enhance,
    );
  }
}

class QuoteFigures {
  const QuoteFigures({
    required this.kwp,
    required this.monthUnits,
    required this.yearUnits,
    required this.dayUnits,
    required this.useMonth,
    required this.billOn,
    required this.billBefore,
    required this.billAfter,
    required this.buyYear,
    required this.surplusUnits,
    required this.saveYear,
    required this.saveMonth,
    required this.price,
    required this.discount,
    required this.pay,
    required this.central,
    required this.state,
    required this.net,
    required this.payback,
    required this.steps,
    required this.loadNow,
    required this.loadAfter,
    required this.loadEnhancement,
  });

  final double kwp;
  final List<double> monthUnits;
  final double yearUnits;
  final double dayUnits;
  final double useMonth;
  final bool billOn;
  final double billBefore;
  final double billAfter;
  final double buyYear;
  final double surplusUnits;
  final double saveYear;
  final double saveMonth;
  final double price;
  final double discount;
  final double pay;
  final int central;
  final int state;
  final double net;
  final double payback;
  final List<({String key, int pct, double amount})> steps;
  final double loadNow;
  final double loadAfter;
  final bool loadEnhancement;

  int get subsidy => central + state;

  /// "2 yr 5 mo", as the PDF says it.
  String get paybackShort {
    final months = (payback * 12).round();
    final y = months ~/ 12, m = months % 12;
    if (y > 0 && m > 0) return '$y yr $m mo';
    if (y > 0) return '$y yr';
    return '$m mo';
  }

  /// How much smaller the bill gets, in whole per cent.
  int get billLessPct => billBefore > 0 ? ((billBefore - billAfter) * 100 / billBefore).round() : 0;
}

/// Rupees the Indian way: Rs 1,85,000 written with the rupee sign.
String inr(num n) {
  final v = n.round();
  final s = v.abs().toString();
  String body;
  if (s.length <= 3) {
    body = s;
  } else {
    var head = s.substring(0, s.length - 3);
    final tail = s.substring(s.length - 3);
    final parts = <String>[];
    while (head.length > 2) {
      parts.insert(0, head.substring(head.length - 2));
      head = head.substring(0, head.length - 2);
    }
    if (head.isNotEmpty) parts.insert(0, head);
    body = '${parts.join(',')},$tail';
  }
  return '${v < 0 ? '-' : ''}₹$body';
}

/// A number the Indian way without the sign: 4,970.
String indian(num n) => inr(n).replaceFirst('₹', '');

/// A size without trailing zeros: 3, 3.6, 5.12.
String kwText(num n) {
  final s = n.toStringAsFixed(2);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}
