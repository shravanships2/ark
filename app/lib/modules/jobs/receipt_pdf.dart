import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'jobs_format.dart';
import 'jobs_models.dart';

// A receipt as a PDF (note 13): the company's details from Settings (only what is set, nothing made
// up), the receipt number and date, who paid, the amount in figures and in Indian words, what it is
// for, how it came, its reference, the job, the customer and who received it. Shared from the phone
// (WhatsApp, mail); on a PC it is saved and opened.

/// Everything a receipt says, worked out from its row and the job.
class ReceiptFacts {
  const ReceiptFacts({
    required this.company,
    required this.receiptNo,
    required this.at,
    required this.payer,
    required this.amount,
    required this.kind,
    required this.mode,
    required this.reference,
    required this.jobNo,
    required this.jobFile,
    required this.customer,
    required this.receivedBy,
    this.forWhat = '',
    this.reversed,
    this.refund = false,
    this.clearing = false,
  });

  final CompanyDetails company;
  final int receiptNo;
  final DateTime at;
  final String payer;
  final double amount;

  /// What it is for: Booking amount, Margin money, Loan disbursement 1.
  final String kind;
  final String mode;
  final String reference;

  /// STG-2026-051, and the stored STG_2026_051 for the file's name.
  final String jobNo;
  final String jobFile;
  final String customer;
  final String receivedBy;

  /// Where it went: "To At booking ₹44,500 · Before dispatch ₹5,500".
  final String forWhat;

  /// The reason, when the receipt was reversed: the PDF says it no longer counts.
  final String? reversed;
  final bool refund;

  /// A cheque or draft not cleared yet.
  final bool clearing;

  String get fileName => '${refund ? 'Refund' : 'Receipt'}_${receiptNo}_$jobFile.pdf';
}

/// The receipt as PDF bytes, on A5, in Inter ([regular] and [bold], which carry the ₹ sign).
Future<Uint8List> receiptPdf(ReceiptFacts f, {required pw.Font regular, required pw.Font bold}) {
  const green = PdfColor.fromInt(0xFF2E7D32);
  const ink = PdfColor.fromInt(0xFF1C1C1E);
  const gray = PdfColor.fromInt(0xFF6B6B70);
  const line = PdfColor.fromInt(0xFFE6E6EB);
  const mint = PdfColor.fromInt(0xFFE7F3E8);
  const red = PdfColor.fromInt(0xFFC4261D);
  const redSoft = PdfColor.fromInt(0xFFFDECEB);
  pw.TextStyle style(double size, {bool strong = false, PdfColor color = ink}) => pw.TextStyle(font: strong ? bold : regular, fontSize: size, color: color);
  pw.Widget row(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 92, child: pw.Text(label, style: style(9.5, color: gray))),
          pw.Expanded(child: pw.Text(value, style: style(10))),
        ]),
      );
  final c = f.company;
  final contact = [if (c.phone.isNotEmpty) c.phone, if (c.email.isNotEmpty) c.email].join(' · ');
  final doc = pw.Document(title: '${f.refund ? 'Refund' : 'Receipt'} ${f.receiptNo}', author: c.name.isEmpty ? null : c.name, creator: 'Arka');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    margin: const pw.EdgeInsets.all(28),
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
    build: (context) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            if (c.name.isNotEmpty) pw.Text(c.name, style: style(15, strong: true)),
            if (c.address.isNotEmpty) pw.Padding(padding: const pw.EdgeInsets.only(top: 2), child: pw.Text(c.address, style: style(9, color: gray))),
            if (contact.isNotEmpty) pw.Text(contact, style: style(9, color: gray)),
            if (c.gstin.isNotEmpty) pw.Text('GSTIN ${c.gstin}', style: style(9, color: gray)),
          ]),
        ),
        pw.SizedBox(width: 12),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text(f.refund ? 'REFUND' : 'RECEIPT', style: style(13, strong: true, color: green)),
          pw.Text('No. ${f.receiptNo}', style: style(10, strong: true)),
          pw.Text(fullDate(Ist.of(f.at)), style: style(9, color: gray)),
        ]),
      ]),
      pw.SizedBox(height: 12),
      pw.Divider(color: line, thickness: 1),
      pw.SizedBox(height: 8),
      pw.Text(f.refund ? 'Paid back to' : 'Received from', style: style(9, color: gray)),
      pw.Text(f.payer, style: style(13, strong: true)),
      pw.SizedBox(height: 10),
      pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(color: mint, borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(inr(f.amount), style: style(22, strong: true)),
          pw.SizedBox(height: 3),
          pw.Text(rupeesInWords(f.amount), style: style(10)),
        ]),
      ),
      pw.SizedBox(height: 10),
      row(f.refund ? 'What' : 'For', f.kind),
      row('How', f.mode),
      if (f.reference.isNotEmpty) row('Reference', f.reference),
      if (f.forWhat.isNotEmpty) row('Goes to', f.forWhat),
      row('Job', f.jobNo),
      row('Customer', f.customer),
      row(f.refund ? 'Paid by' : 'Received by', f.receivedBy),
      row('Date and time', '${fullDate(Ist.of(f.at))}, ${clockWords(f.at)}'),
      if (f.clearing) pw.Padding(padding: const pw.EdgeInsets.only(top: 8), child: pw.Text('Subject to the cheque or draft clearing.', style: style(9, color: gray))),
      if (f.reversed != null)
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 10),
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(color: redSoft, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Text('Reversed: ${f.reversed}. This receipt no longer counts.', style: style(10, strong: true, color: red)),
        ),
      pw.Spacer(),
      pw.Divider(color: line, thickness: 1),
      pw.Row(children: [
        pw.Expanded(child: pw.Text('${f.refund ? 'Paid by' : 'Received by'} ${f.receivedBy}', style: style(9, color: gray))),
        pw.Text('Signature', style: style(9, color: gray)),
      ]),
    ]),
  ));
  return doc.save();
}

/// Inter, from the app's own fonts.
Future<({pw.Font regular, pw.Font bold})> receiptFonts() async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter-Bold.ttf'));
  return (regular: regular, bold: bold);
}

/// Hands the PDF over: on Android the share sheet (WhatsApp, mail); on a PC it is saved in Downloads
/// (or Documents) and opened. Returns the words to show, or null when the share sheet said it all.
Future<String?> deliverReceipt(Uint8List bytes, String fileName, {required String text}) async {
  if (!kIsWeb && Platform.isAndroid) {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: 'application/pdf', name: fileName)], text: text, subject: text);
    return null;
  }
  Directory? dir;
  try {
    dir = await getDownloadsDirectory();
  } catch (_) {
    dir = null;
  }
  dir ??= await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  var opened = false;
  try {
    opened = await launchUrl(Uri.file(file.path));
  } catch (_) {
    opened = false;
  }
  return opened ? 'Saved in ${dir.path} and opened.' : 'Saved: ${file.path}';
}
