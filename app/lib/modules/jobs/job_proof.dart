import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/offline.dart';
import '../../core/data/photos.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_widgets.dart';
import 'money_entry.dart';

// Step proof on the phone and the PC: the photos (taken on Android, chosen from files on Windows,
// shrunk on the device and uploaded to the private job-files bucket), the typed values, the dates and
// the choices a step asks for, and the thumbnails of photos already kept.

/// The private bucket of every job file: step proof under `<job id>/steps/<step id>/`, receipt and
/// cheque photos under `<job id>/money/`.
const jobFilesBucket = 'job-files';

/// `<job id>/steps/<step id>/<field key>-<millis>.jpg`.
String stepPhotoPath(String jobId, String stepId, String fieldKey) => '$jobId/steps/$stepId/${photoName(fieldKey)}';

/// `<job id>/money/<what>-<millis>.jpg`.
String moneyPhotoPath(String jobId, String what) => '$jobId/money/${photoName(what)}';

/// Where photos come from and go: the camera or the files, the bucket, the signed links to show them,
/// and the place they were taken. One seam, so a test can stand in for the camera and the bucket.
class JobPhotoStore {
  const JobPhotoStore();

  /// The camera is offered on Android; on Windows a photo is chosen from the PC's files.
  bool get hasCamera => canTakePhoto;

  Future<Uint8List?> pick({required bool camera}) => pickPhoto(camera: camera);

  Future<StoredPhoto> upload(String path, Uint8List jpeg, {double? lat, double? lng}) =>
      uploadPhoto(bucket: jobFilesBucket, path: path, jpeg: jpeg, lat: lat, lng: lng);

  /// The pictures of kept photos, by path; paths that fail are left out.
  Future<Map<String, ImageProvider>> images(List<String> paths) async {
    try {
      final links = await signedPhotoUrls(jobFilesBucket, paths);
      return {for (final e in links.entries) e.key: NetworkImage(e.value)};
    } catch (_) {
      return const {};
    }
  }

  /// Where the phone is, for the photo's record; null on a PC, or when the place is off or slow.
  Future<({double lat, double lng})?> place() async {
    if (!canTakePhoto) return null;
    try {
      final p = await currentPosition().timeout(const Duration(seconds: 8));
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      return null;
    }
  }
}

final jobPhotoStoreProvider = Provider<JobPhotoStore>((ref) => const JobPhotoStore());

/// The pictures of kept photos, by their paths joined with new lines (one read for a whole sheet).
final jobPhotoImagesProvider = FutureProvider.autoDispose.family<Map<String, ImageProvider>, String>((ref, joined) async {
  final paths = [for (final p in joined.split('\n')) if (p.isNotEmpty) p];
  if (paths.isEmpty) return const {};
  return ref.watch(jobPhotoStoreProvider).images(paths);
});

/// One photo being added: the picture taken (for its thumbnail) and, once uploaded, the stored photo.
/// With no network the photo stays on the phone ([onPhone]) with the path it will have, and goes up
/// with the step's Done from the outbox (note 47).
class PhotoSlot {
  PhotoSlot({this.bytes, this.stored, this.path, this.takenAt, this.lat, this.lng});

  PhotoSlot.kept(StoredPhoto photo) : this(stored: photo);

  final Uint8List? bytes;
  StoredPhoto? stored;
  bool failed = false;

  /// Kept on the phone until the network returns.
  bool onPhone = false;

  /// Where it goes in the bucket, when it is uploaded.
  final String? path;
  final DateTime? takenAt;
  double? lat;
  double? lng;

  bool get uploading => stored == null && !failed && !onPhone;
}

/// A photo kept on the phone for a Done saved offline: which proof field it is for, its picture, and
/// the path, time and place it will be stored with.
class PhonePhoto {
  const PhonePhoto({required this.field, required this.bytes, required this.path, required this.at, this.lat, this.lng});

  final String field;
  final Uint8List bytes;
  final String path;
  final DateTime at;
  final double? lat;
  final double? lng;
}

/// Picks a photo and uploads it to [path]; the slot fills in as it goes. With no network it stays on
/// the phone. Returns words when the file is not a photo, null otherwise (also when the person cancels).
Future<String?> addPhotoTo(
  JobPhotoStore store, {
  required bool camera,
  required String Function() path,
  required void Function(PhotoSlot slot) onAdded,
  required VoidCallback onChanged,
  Future<({double lat, double lng})?> Function()? place,
}) async {
  Uint8List? bytes;
  try {
    bytes = await store.pick(camera: camera);
  } on FormatException {
    return 'That file is not a photo. Pick a photo.';
  } catch (_) {
    return 'The photo could not be opened. Try again.';
  }
  if (bytes == null) return null;
  final slot = PhotoSlot(bytes: bytes, path: path(), takenAt: DateTime.now());
  onAdded(slot);
  final where = place == null ? null : await place();
  slot.lat = where?.lat;
  slot.lng = where?.lng;
  try {
    slot.stored = await store.upload(slot.path!, bytes, lat: where?.lat, lng: where?.lng);
  } catch (e) {
    if (isOfflineError(e)) {
      slot.onPhone = true;
    } else {
      slot.failed = true;
    }
  }
  onChanged();
  return null;
}

/// What is being entered for a step's proof: the typed values, the dates, the choices, the answers
/// and the photos, by field key, plus the extra photos.
class ProofDraft extends ChangeNotifier {
  ProofDraft({required this.jobId, required this.stepId, required this.fields, Map<String, dynamic> start = const {}, List<StoredPhoto> photos = const []}) {
    for (final f in fields) {
      final v = start[f.key];
      switch (f.type) {
        case 'number':
        case 'text':
          final t = TextEditingController(
            text: switch (v) {
              null => '',
              num n when f.unit == '₹' && n == n.roundToDouble() => groupedDigits('${n.toInt()}'),
              num n => plainNumber(n),
              _ => '$v',
            },
          );
          t.addListener(_changed);
          _text[f.key] = t;
        case 'date':
          dates[f.key] = readDate(v);
        case 'choice':
          if (v is String) choices[f.key] = v;
        case 'yesno':
          if (v is bool) answers[f.key] = v;
        case 'photo':
          slots[f.key] = [for (final p in _stored(v)) PhotoSlot.kept(p)];
        case 'checklist':
          ticks[f.key] = {...checkedKeys(v)};
      }
    }
    slots[extraPhotosKey] = [for (final p in _stored(start[extraPhotosKey])) PhotoSlot.kept(p)];
    if (photos.isNotEmpty) {
      final first = fields.where((f) => f.isPhoto).firstOrNull;
      slots[first?.key ?? extraPhotosKey]!.addAll([for (final p in photos) PhotoSlot.kept(p)]);
    }
  }

  /// A draft for [step], with photos taken on the step's own page going to its first photo field.
  factory ProofDraft.forStep(String jobId, JobStep step, {List<StoredPhoto> photos = const []}) =>
      ProofDraft(jobId: jobId, stepId: step.id, fields: step.proof, photos: photos);

  static List<StoredPhoto> _stored(Object? v) => v is List ? [for (final x in v) if (StoredPhoto.fromJson(x) != null) StoredPhoto.fromJson(x)!] : const [];

  final String jobId;
  final String stepId;
  final List<ProofField> fields;
  final _text = <String, TextEditingController>{};
  final dates = <String, DateTime?>{};
  final choices = <String, String>{};
  final answers = <String, bool>{};
  final slots = <String, List<PhotoSlot>>{};

  /// The ticked lines of each checklist field.
  final ticks = <String, Set<String>>{};
  ({double lat, double lng})? _place;
  bool _placeAsked = false;
  bool _disposed = false;

  TextEditingController text(String key) => _text.putIfAbsent(key, TextEditingController.new);

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void setDate(String key, DateTime? day) {
    dates[key] = day;
    _changed();
  }

  void choose(String key, String option) {
    choices[key] = option;
    _changed();
  }

  void answer(String key, bool yes) {
    answers[key] = yes;
    _changed();
  }

  /// Ticks a checklist line, or takes the tick off.
  void tick(String key, String item) {
    final set = ticks.putIfAbsent(key, () => <String>{});
    if (!set.remove(item)) set.add(item);
    _changed();
  }

  void remove(String key, PhotoSlot slot) {
    slots[key]?.remove(slot);
    _changed();
  }

  Future<({double lat, double lng})?> place(JobPhotoStore store) async {
    if (!_placeAsked) {
      _placeAsked = true;
      _place = await store.place();
    }
    return _place;
  }

  /// Takes or picks a photo for [key] and uploads it under the step. Returns words when it failed.
  Future<String?> addPhoto(JobPhotoStore store, String key, {required bool camera}) => addPhotoTo(
        store,
        camera: camera,
        path: () => stepPhotoPath(jobId, stepId, key == extraPhotosKey ? 'extra' : key),
        onAdded: (slot) {
          slots.putIfAbsent(key, () => []).add(slot);
          _changed();
        },
        onChanged: _changed,
        place: () => place(store),
      );

  /// What has been given for one field, as [values] holds it (a photo kept on the phone counts).
  bool filled(ProofField f) {
    final v = values(withPhone: true)[f.key];
    return proofIssue(f, v) == null && !_blankValue(v);
  }

  static bool _blankValue(Object? v) => v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty);

  /// The values as the database takes them (p_values): numbers as numbers, dates as yyyy-mm-dd,
  /// photos as lists of stored photos, a checklist as its ticked keys; nothing for what was left empty.
  /// [withPhone] adds the photos kept on the phone, as they will be stored, for the checks before
  /// saving (the outbox uploads them first).
  Map<String, dynamic> values({bool withPhone = false}) {
    final out = <String, dynamic>{};
    for (final f in fields) {
      switch (f.type) {
        case 'number':
          final raw = text(f.key).text.trim();
          if (raw.isEmpty) continue;
          final x = double.tryParse(raw.replaceAll(',', '').replaceAll('₹', '').trim());
          out[f.key] = x == null ? raw : (x == x.roundToDouble() ? x.toInt() : x);
        case 'text':
          final raw = text(f.key).text.trim();
          if (raw.isNotEmpty) out[f.key] = raw;
        case 'date':
          final d = dates[f.key];
          if (d != null) out[f.key] = Ist.dateParam(d);
        case 'choice':
          final c = choices[f.key];
          if (c != null) out[f.key] = c;
        case 'yesno':
          final a = answers[f.key];
          if (a != null) out[f.key] = a;
        case 'photo':
          final kept = [for (final s in slots[f.key] ?? const <PhotoSlot>[]) ..._photoValue(s, withPhone)];
          if (kept.isNotEmpty) out[f.key] = kept;
        case 'checklist':
          final ticked = ticks[f.key] ?? const <String>{};
          final ordered = [for (final i in f.items) if (ticked.contains(i.key)) i.key];
          if (ordered.isNotEmpty) out[f.key] = ordered;
      }
    }
    final extra = [for (final s in slots[extraPhotosKey] ?? const <PhotoSlot>[]) ..._photoValue(s, withPhone)];
    if (extra.isNotEmpty) out[extraPhotosKey] = extra;
    return out;
  }

  static List<Map<String, dynamic>> _photoValue(PhotoSlot s, bool withPhone) {
    if (s.stored != null) return [s.stored!.toJson()];
    if (withPhone && s.onPhone && s.path != null) return [StoredPhoto(path: s.path!, at: s.takenAt ?? DateTime.now(), lat: s.lat, lng: s.lng).toJson()];
    return const [];
  }

  bool get uploading => slots.values.any((l) => l.any((s) => s.uploading));
  bool get failed => slots.values.any((l) => l.any((s) => s.failed));

  /// Photos taken with no network, kept on the phone: the Done then goes through the outbox.
  bool get hasPhotosOnPhone => slots.values.any((l) => l.any((s) => s.onPhone && s.stored == null));

  /// The photos kept on the phone, with the field each is for.
  List<PhonePhoto> photosOnPhone() => [
        for (final e in slots.entries)
          for (final s in e.value)
            if (s.onPhone && s.stored == null && s.bytes != null && s.path != null)
              PhonePhoto(field: e.key, bytes: s.bytes!, path: s.path!, at: s.takenAt ?? DateTime.now(), lat: s.lat, lng: s.lng),
      ];

  /// What stops it from being saved, in plain words; null when it can be saved.
  String? problem() {
    if (uploading) return 'Wait a moment: a photo is still uploading.';
    if (failed) return 'A photo did not upload. Remove it and add it again.';
    return proofWords(fields, values(withPhone: true));
  }

  @override
  void dispose() {
    _disposed = true;
    for (final t in _text.values) {
      t.dispose();
    }
    super.dispose();
  }
}

/// A photo as a 72 px rounded square: the picture (or a soft tile while it loads), a ring while it
/// uploads, red when it failed, and a small cross to take it out.
class ProofThumb extends StatelessWidget {
  const ProofThumb({super.key, this.bytes, this.image, this.uploading = false, this.failed = false, this.onPhone = false, this.onRemove, this.onTap, this.size = 72});

  final Uint8List? bytes;
  final ImageProvider? image;
  final bool uploading;
  final bool failed;

  /// Kept on the phone until the network returns: a small mark in the corner.
  final bool onPhone;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    final picture = image ?? (bytes == null ? null : MemoryImage(bytes!));
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(color: ArkaColors.waitBg, borderRadius: radius),
              alignment: Alignment.center,
              child: const Icon(ArkaIcons.gallery, size: 22, color: ArkaColors.ink3),
            ),
          ),
          if (picture != null)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: radius,
                child: Image(image: picture, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (context, error, stack) => const SizedBox.shrink()),
              ),
            ),
          if (uploading)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: radius),
                alignment: Alignment.center,
                child: const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
              ),
            ),
          if (failed)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(color: const Color(0x33C4261D), borderRadius: radius, border: Border.all(color: ArkaColors.late, width: 2)),
                alignment: Alignment.center,
                child: const Icon(ArkaIcons.warning, size: 20, color: ArkaColors.late),
              ),
            ),
          if (onPhone)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                child: const Icon(ArkaIcons.offline, size: 12, color: Colors.white),
              ),
            ),
          if (onRemove != null)
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                  child: const Icon(ArkaIcons.close, size: 13, color: Colors.white),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Kept photos as a row of thumbnails, read through signed links; a tap shows one large.
class StoredPhotos extends ConsumerWidget {
  const StoredPhotos(this.paths, {super.key, this.size = 64});

  final List<String> paths;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (paths.isEmpty) return const SizedBox.shrink();
    final images = ref.watch(jobPhotoImagesProvider(paths.join('\n'))).valueOrNull ?? const <String, ImageProvider>{};
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final p in paths)
        ProofThumb(
          image: images[p],
          size: size,
          onTap: images[p] == null ? null : () => showPhoto(context, images[p]!),
        ),
    ]);
  }
}

/// One photo large, over the page; a tap closes it.
Future<void> showPhoto(BuildContext context, ImageProvider image) => showDialog<void>(
      context: context,
      barrierColor: const Color(0xE6000000),
      builder: (dialog) => GestureDetector(
        onTap: () => Navigator.of(dialog).pop(),
        child: InteractiveViewer(child: Center(child: Image(image: image, fit: BoxFit.contain))),
      ),
    );

/// The buttons that add a photo: Take a photo and Choose on Android, Choose a photo on a PC.
class AddPhotoButtons extends StatelessWidget {
  const AddPhotoButtons({super.key, required this.camera, required this.onAdd, this.another = false});

  final bool camera;
  final void Function(bool camera) onAdd;

  /// A photo is there already: the words say "another".
  final bool another;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (camera) ArkaButton(another ? 'Take another' : 'Take a photo', icon: ArkaIcons.camera, kind: ArkaButtonKind.tint, small: true, onPressed: () => onAdd(true)),
      ArkaButton(camera ? 'Choose' : (another ? 'Choose another' : 'Choose a photo'), icon: ArkaIcons.gallery, kind: camera ? ArkaButtonKind.gray : ArkaButtonKind.tint, small: true, onPressed: () => onAdd(false)),
    ]);
  }
}

/// The fields of a step's proof, in the proof's order: typed values in a form (a number with its unit,
/// a text with its shape, a date), photos with their count, choices and yes or no as chips, then the
/// extra photos any step takes. Each field says Required until it is given, or Optional.
class ProofFields extends ConsumerWidget {
  const ProofFields({super.key, required this.draft, required this.now, required this.onProblem, this.extra = true, this.inArka = const {}});

  final ProofDraft draft;
  final DateTime now;

  /// Words when a photo could not be added.
  final ValueChanged<String> onProblem;

  /// Offer the extra photos.
  final bool extra;

  /// The document kinds the job has in Arka (received or verified): a checklist line for one of them
  /// says "In Arka".
  final Set<String> inArka;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(jobPhotoStoreProvider);
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final blocks = <Widget>[];
        final form = <Widget>[];
        void flush() {
          if (form.isEmpty) return;
          blocks.add(Padding(padding: const EdgeInsets.only(top: 14), child: ArkaForm(children: [...form])));
          form.clear();
        }

        for (final f in draft.fields) {
          if (f.isTyped) {
            form.add(_typed(context, f));
            continue;
          }
          flush();
          if (f.isPhoto) {
            blocks.addAll(_photos(context, store, f.key, f.label, mark: _mark(f), count: _count(f)));
          } else if (f.isChecklist) {
            blocks.addAll(_checklist(f));
          } else {
            final options = f.type == 'yesno' ? const ['Yes', 'No'] : f.options;
            final picked = f.type == 'yesno' ? (draft.answers[f.key] == null ? null : (draft.answers[f.key]! ? 'Yes' : 'No')) : draft.choices[f.key];
            blocks.add(ArkaLabel(f.label, trailing: _mark(f)));
            blocks.add(ArkaChips(children: [
              for (final o in options)
                ArkaChip(o, state: picked == o ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => f.type == 'yesno' ? draft.answer(f.key, o == 'Yes') : draft.choose(f.key, o)),
            ]));
          }
        }
        flush();
        if (extra) {
          blocks.addAll(_photos(
            context,
            store,
            extraPhotosKey,
            'More photos',
            mark: Text('Optional', style: ArkaType.label),
            count: _plural(draft.slots[extraPhotosKey]?.length ?? 0),
            compact: true,
          ));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: blocks);
      },
    );
  }

  static String _plural(int n) => n == 0 ? '' : (n == 1 ? '1 photo' : '$n photos');

  String _count(ProofField f) {
    final n = draft.slots[f.key]?.length ?? 0;
    if (n == 0) return '';
    return f.required && f.min > 1 ? '$n of ${f.min}' : _plural(n);
  }

  /// Required (amber) until given, then a green tick; Optional in gray.
  Widget _mark(ProofField f) {
    if (draft.filled(f)) return const Icon(ArkaIcons.check, size: 16, color: ArkaColors.ok);
    if (f.required) return Text('Required', style: ArkaType.tiny.copyWith(color: ArkaColors.cust, fontWeight: FontWeight.w600));
    return Text('Optional', style: ArkaType.tiny);
  }

  Widget _typed(BuildContext context, ProofField f) {
    if (f.type == 'date') {
      final d = draft.dates[f.key];
      return ArkaField(
        label: f.label,
        value: d == null ? null : dayWords(d, now: now),
        placeholder: 'Pick the day',
        trailing: _mark(f),
        onTap: () async {
          final picked = await pickOfficeDate(context, initial: d, last: Ist.dayOf(now).add(const Duration(days: 60)), now: now);
          if (picked != null) draft.setDate(f.key, picked);
        },
      );
    }
    final number = f.type == 'number';
    final rupees = number && f.unit == '₹';
    final shape = f.pattern == null ? null : patternWords(f.pattern!);
    return ArkaField(
      label: f.label,
      child: Row(children: [
        if (rupees) ...[
          Padding(padding: const EdgeInsets.only(right: 2), child: Text('₹', style: ArkaType.fieldValue)),
          // An amount is typed as money everywhere in Arka: whole rupees, grouped the Indian way (2,500).
          Expanded(
            child: TextField(
              controller: draft.text(f.key),
              keyboardType: TextInputType.number,
              inputFormatters: const [IndianGrouping()],
              style: ArkaType.fieldValue.copyWith(fontFeatures: ArkaType.tabular),
              cursorColor: ArkaColors.tint,
              decoration: InputDecoration(isCollapsed: true, isDense: true, border: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, hintText: '0', hintStyle: ArkaType.fieldPlaceholder),
            ),
          ),
        ] else
          Expanded(
            child: ArkaFieldText(
              controller: draft.text(f.key),
              hint: shape ?? (number ? 'A number' : null),
              keyboardType: number || (shape != null) ? const TextInputType.numberWithOptions(decimal: true) : null,
              textCapitalization: TextCapitalization.none,
            ),
          ),
        if (number && !rupees && f.unit != null && f.unit!.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6), child: Text(f.unit!, style: ArkaType.fieldUnit)),
        const SizedBox(width: 10),
        _mark(f),
      ]),
    );
  }

  /// A checklist (the DVVNL file, the bank file): every line with its round check, ticked present as
  /// the file is put together, "In Arka" on a line whose document the job already has, and the count.
  List<Widget> _checklist(ProofField f) {
    final ticked = draft.ticks[f.key] ?? const <String>{};
    final done = f.items.where((i) => ticked.contains(i.key)).length;
    final inArkaCount = f.items.where((i) => i.documentKind != null && inArka.contains(i.documentKind)).length;
    return [
      ArkaLabel(f.label, trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$done of ${f.items.length}', style: ArkaType.label),
        const SizedBox(width: 8),
        _mark(f),
      ])),
      ArkaGroup(inset: ArkaInset.icon, children: [
        for (final i in f.items)
          StepCell(
            check: ticked.contains(i.key) ? ArkaCheckState.done : ArkaCheckState.open,
            title: i.label,
            minHeight: 50,
            trailing: i.documentKind != null && inArka.contains(i.documentKind) ? const ArkaTag('In Arka', status: ArkaStatus.ok, small: true) : null,
            onTap: () => draft.tick(f.key, i.key),
          ),
      ]),
      ArkaCaption(inArkaCount == 0
          ? 'Tick each one as it goes into the file.'
          : 'Tick each one as it goes into the file. "In Arka" means the job already has that document: print it from there.'),
    ];
  }

  List<Widget> _photos(BuildContext context, JobPhotoStore store, String key, String label, {required Widget mark, required String count, bool compact = false}) {
    final slots = draft.slots[key] ?? const <PhotoSlot>[];
    Future<void> add(bool camera) async {
      final words = await draft.addPhoto(store, key, camera: camera);
      if (words != null) onProblem(words);
    }

    return [
      ArkaLabel(label, trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (count.isNotEmpty) ...[Text(count, style: ArkaType.label), const SizedBox(width: 8)],
        mark,
      ])),
      ArkaCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (slots.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in slots)
                  ProofThumb(bytes: s.bytes, uploading: s.uploading, failed: s.failed, onPhone: s.onPhone, onRemove: () => draft.remove(key, s)),
              ]),
            ),
          if (slots.any((s) => s.onPhone))
            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('No network: kept on this phone, it goes up with the step', style: ArkaType.sub)),
          if (slots.isEmpty && compact) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Any other photo worth keeping on this step', style: ArkaType.sub)),
          AddPhotoButtons(camera: store.hasCamera, another: slots.isNotEmpty, onAdd: add),
        ]),
      ),
    ];
  }
}
