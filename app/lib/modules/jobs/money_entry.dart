import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import 'job_proof.dart';
import 'jobs_format.dart';

// The pieces every money form shares: the amount typed with Indian grouping, and a photo kept with the
// money (a receipt, a cheque or draft, a deposit slip), taken or chosen and uploaded to job-files under
// `<job id>/money/`.

/// "50000" as "50,000", with Indian grouping, while the amount is typed.
String groupedDigits(String digits) {
  var clean = digits.replaceAll(RegExp(r'[^0-9]'), '');
  if (clean.isEmpty) return '';
  if (clean.length > 12) clean = clean.substring(0, 12);
  return inr(int.parse(clean)).substring(1);
}

/// Keeps the typed amount grouped the Indian way (1,20,000) as it is typed; whole rupees only.
class IndianGrouping extends TextInputFormatter {
  const IndianGrouping();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = groupedDigits(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// The amount in a typed field, or null when it is not more than 0.
double? typedAmount(TextEditingController t) {
  final v = double.tryParse(t.text.replaceAll(',', '').replaceAll('₹', '').trim());
  return v == null || v <= 0 ? null : v;
}

/// One photo kept with money, as it is taken and uploaded.
class MoneyPhoto {
  PhotoSlot? slot;

  /// The path in job-files once uploaded.
  String? get path => slot?.stored?.path;
  bool get uploading => slot?.uploading ?? false;
  bool get failed => slot?.failed ?? false;

  /// What stops the form, in words; null when the photo is in (or not needed).
  String? problem(String what, {bool needed = true}) {
    if (slot?.onPhone ?? false) return 'There is no network, so the $what could not go up. Save this once the network is back.';
    if (uploading) return 'Wait a moment: the $what is still uploading.';
    if (failed) return 'The $what did not upload. Take it again.';
    if (needed && path == null) return 'Add the $what.';
    return null;
  }
}

/// A cell for a photo kept with money: the thumbnail, what it is and when it was added, and Add or
/// Retake. On Android it asks camera or gallery; on a PC it opens the files.
class MoneyPhotoCell extends ConsumerWidget {
  const MoneyPhotoCell({
    super.key,
    required this.what,
    required this.jobId,
    required this.file,
    required this.photo,
    required this.onChanged,
    this.needed = 'Needed before you can save',
    this.onProblem,
  });

  /// "Receipt photo", "Photo of the cheque".
  final String what;
  final String jobId;

  /// The word in the file's name: receipt, cheque, deposit-slip.
  final String file;
  final MoneyPhoto photo;
  final VoidCallback onChanged;
  final String needed;
  final ValueChanged<String>? onProblem;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final store = ref.read(jobPhotoStoreProvider);
    var camera = false;
    if (store.hasCamera) {
      final pick = await showArkaSheet<bool>(
        context,
        builder: (sheet) => ArkaSheet(
          title: what,
          children: [
            const ArkaGap(14),
            ArkaGroup(children: [
              ArkaCell(leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.green), title: 'Take a photo', dense: true, chevron: true, onTap: () => Navigator.pop(sheet, true)),
              ArkaCell(leading: const ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.blue), title: 'Choose from the gallery', dense: true, chevron: true, onTap: () => Navigator.pop(sheet, false)),
            ]),
          ],
        ),
      );
      if (pick == null) return;
      camera = pick;
    }
    final words = await addPhotoTo(
      store,
      camera: camera,
      path: () => moneyPhotoPath(jobId, file),
      onAdded: (slot) {
        photo.slot = slot;
        onChanged();
      },
      onChanged: onChanged,
      place: store.place,
    );
    if (words != null) onProblem?.call(words);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slot = photo.slot;
    final String line;
    if (slot == null) {
      line = needed;
    } else if (slot.failed) {
      line = 'Did not upload: take it again';
    } else if (slot.uploading) {
      line = 'Uploading';
    } else {
      line = 'Added ${clockWords(slot.stored!.at)} · kept with the receipt';
    }
    return ArkaCell(
      leading: slot == null
          ? const ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.gray)
          : ProofThumb(bytes: slot.bytes, uploading: slot.uploading, failed: slot.failed, size: 40),
      title: what,
      titleStyle: ArkaType.titleSmall,
      subtitle: line,
      subtitleStyle: slot != null && slot.failed ? ArkaType.subRed : null,
      trailing: ArkaButton(slot == null ? 'Add' : 'Retake', kind: ArkaButtonKind.tint, small: true, onPressed: () => _add(context, ref)),
    );
  }
}
