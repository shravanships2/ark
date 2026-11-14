import 'dart:io' show Directory, File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/contact.dart';
import '../../core/data/photos.dart';
import 'lead_actions.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

/// The file of a quote (notes 30 and 32): the PDF or a photo kept in `lead-files` under
/// `<lead id>/quotes/`, opened and shared on WhatsApp for every quote ever sent.
///
/// A photo is taken with the camera on a phone, or chosen from the PC's files on Windows. Choosing a PDF
/// needs a file picker package that the app does not have yet (see MODULE.md); until then a quote's PDF
/// goes in as a photo or a screenshot of it.
class QuoteFile {
  const QuoteFile({required this.bytes, required this.extension, required this.contentType});

  final Uint8List bytes;

  /// `pdf`, `jpg` or `png`.
  final String extension;
  final String contentType;

  bool get isPdf => extension == 'pdf';
}

/// The content type of a stored file, from its name.
String fileContentType(String path) {
  final p = path.toLowerCase();
  if (p.endsWith('.pdf')) return 'application/pdf';
  if (p.endsWith('.png')) return 'image/png';
  return 'image/jpeg';
}

/// Where a quote's file goes: `<lead id>/quotes/<quote id>-<millis>.<ext>` in lead-files.
String quoteFilePath(String leadId, String quoteId, String extension) =>
    '$leadId/quotes/$quoteId-${DateTime.now().millisecondsSinceEpoch}.$extension';

/// Takes (a phone) or picks (a PC) the quote's photo, shrunk like every photo Arka keeps. Null when the
/// person cancels. Throws a FormatException when the file is not a photo.
Future<QuoteFile?> pickQuoteFile() async {
  final jpeg = await pickPhoto(camera: canTakePhoto, maxSide: 2000);
  if (jpeg == null) return null;
  return QuoteFile(bytes: jpeg, extension: 'jpg', contentType: 'image/jpeg');
}

/// Uploads [file] for [quote] and puts it on the quote (quote_attach). Returns the quote as it is now.
Future<QuoteRow> uploadQuoteFile(LeadsRepository repo, {required String leadId, required String quote, required QuoteFile file}) async {
  final path = quoteFilePath(leadId, quote, file.extension);
  await repo.uploadLeadFile(path, file.bytes, contentType: file.contentType);
  return repo.attachQuote(quote, path);
}

/// Attach (or replace) the file of a quote that has none: pick, upload, quote_attach.
Future<void> attachQuoteFile(BuildContext context, LeadPage page, QuoteRow q) async {
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final file = await pickQuoteFile();
    if (file == null) return;
    await uploadQuoteFile(container.read(leadsRepositoryProvider), leadId: page.lead.id, quote: q.id, file: file);
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'File added to ${q.label}.');
  } on FormatException {
    if (context.mounted) leadToast(context, 'That file is not a photo.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// Opens the quote's file (a signed link, in the phone's or the PC's viewer), else its Quote Maker link.
Future<void> openQuoteFile(BuildContext context, QuoteRow q) async {
  final repo = ProviderScope.containerOf(context, listen: false).read(leadsRepositoryProvider);
  String? url;
  try {
    url = q.hasFile ? await repo.photoLink(q.filePath!) : q.linkUrl;
  } catch (_) {
    url = null;
  }
  var opened = false;
  if (url != null) {
    try {
      opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened && context.mounted) leadToast(context, url == null ? 'The file could not be found. Try again.' : 'The file did not open on this device.');
}

/// The words that go with a shared quote: "Namaste Ritu, here is our quote Q-0118: 4 kW, Rs 2,40,000.
/// It holds until 15 Nov."
String quoteShareText(LeadPage page, QuoteRow q, {required DateTime now}) {
  final lead = page.lead;
  final what = [
    if (q.systemKw != null) '${plainNumber(q.systemKw)} kW',
    if (q.price != null) rupees(q.price! - q.discount),
  ].join(', ');
  return [
    'Namaste ${lead.firstName}, here is our quote ${q.label}${what.isEmpty ? '' : ': $what'}.',
    if (q.validUntil != null) 'It holds until ${OfficeTime.date(q.validUntil!, now: now)}.',
    if (!q.hasFile && q.hasLink) q.linkUrl!,
  ].join(' ');
}

/// Shares the quote on WhatsApp: on a phone the share sheet with the file; on a PC the file is saved in
/// Downloads and opened, and WhatsApp opens on the customer's chat with the words, to attach it there. A
/// quote with only a link sends the link. Returns the words to show, or null when the share sheet said it.
Future<String?> shareQuote(BuildContext context, LeadPage page, QuoteRow q, {required DateTime now}) async {
  final repo = ProviderScope.containerOf(context, listen: false).read(leadsRepositoryProvider);
  final text = quoteShareText(page, q, now: now);
  final phone = page.lead.mainPhone;
  if (!q.hasFile) {
    if (phone == null) return 'No number on the lead to send it to.';
    final ok = await openWhatsApp(phone, text: text);
    return ok ? null : 'WhatsApp did not open on this device.';
  }
  final path = q.filePath!;
  final name = '${q.label.replaceAll(' ', '-')}${path.substring(path.lastIndexOf('.'))}';
  final bytes = await repo.downloadLeadFile(path);
  if (!kIsWeb && Platform.isAndroid) {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: fileContentType(path), name: name)], text: text, subject: text);
    return null;
  }
  Directory? dir;
  try {
    dir = await getDownloadsDirectory();
  } catch (_) {
    dir = null;
  }
  dir ??= await getApplicationDocumentsDirectory();
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes, flush: true);
  try {
    await launchUrl(Uri.file(file.path));
  } catch (_) {
    // the path is in the words below
  }
  final chat = phone == null ? false : await openWhatsApp(phone, text: text);
  return chat ? 'Saved in ${dir.path}. Attach it in the WhatsApp chat that opened.' : 'Saved: ${file.path}';
}

/// Share with its words on the screen: the toast, or the error in plain words.
Future<void> shareQuoteWithWords(BuildContext context, LeadPage page, QuoteRow q, {required DateTime now}) async {
  try {
    final words = await shareQuote(context, page, q, now: now);
    if (words != null && context.mounted) leadToast(context, words);
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}
