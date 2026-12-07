import 'package:flutter_test/flutter_test.dart';

import 'package:arka/modules/leads/roof_design.dart';

/// The Roof design row of the lead page (request R95): its words from a plan SuryaX saved.
void main() {
  RoofPlan plan({Map<String, dynamic> summary = const {'kwp': 4.96, 'panels': 8, 'fits': true}, int version = 3, String? pdfFile, int? pdfVersion}) =>
      RoofPlan.fromMap({
        'id': 'plan-20261207-abcde',
        'lead_id': 'lead-1',
        'version': version,
        'summary': summary,
        'updated_by': 'staff-1',
        'updated_at': '2026-12-07T04:50:00Z',
        'pdf_file': pdfFile,
        'pdf_at': pdfFile == null ? null : '2026-12-07T05:10:00Z',
        'pdf_version': pdfVersion,
      });

  test('the title is the size and the panels', () {
    expect(roofDesignTitle(plan()), '4.96 kWp · 8 panels');
    expect(roofDesignTitle(plan(summary: const {'kwp': 5.0, 'panels': 1})), '5 kWp · 1 panel');
    expect(roofDesignTitle(plan(summary: const {})), 'Roof design');
  });

  test('the line says whether the PDF is shared, who saved the plan, and what needs a look', () {
    final none = roofDesignLine(plan(), by: 'Rajkumar');
    expect(none, startsWith('PDF not shared yet · Rajkumar, '));
    final shared = roofDesignLine(plan(pdfFile: '1AbCdEfGhIjKl', pdfVersion: 3), by: 'Rajkumar', plans: 2);
    expect(shared, startsWith('Design PDF · Rajkumar, '));
    expect(shared, endsWith(' · 2 plans'));
    expect(roofDesignLine(plan(pdfFile: '1AbCdEfGhIjKl', pdfVersion: 2)), startsWith('Design PDF, of an earlier version · '));
    expect(roofDesignLine(plan(summary: const {'kwp': 4.96, 'panels': 8, 'fits': true, 'overhang': '120 mm past wall 2'})), contains(' · Overhang'));
    expect(roofDesignLine(plan(summary: const {'kwp': 4.96, 'panels': 8, 'fits': false})), contains(' · Does not fit'));
  });

  test('a plan knows when it changed after its PDF', () {
    expect(plan(pdfFile: '1AbCdEfGhIjKl', pdfVersion: 3).pdfIsOlder, isFalse);
    expect(plan(pdfFile: '1AbCdEfGhIjKl', pdfVersion: 1).pdfIsOlder, isTrue);
    expect(plan().hasPdf, isFalse);
  });
}
