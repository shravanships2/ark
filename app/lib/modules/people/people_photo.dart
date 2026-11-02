import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../core/ui/arka_ui.dart';
import 'people_repository.dart';

/// The camera is offered on the Android phone; on Windows a photo is chosen from the PC's files.
bool get canTakePhoto => !kIsWeb && Platform.isAndroid;

/// Picks a photo from the camera or the gallery (the files on Windows) and makes it small for the
/// profile. Null when the person cancels.
Future<Uint8List?> pickProfilePhoto({required bool camera}) async {
  final file = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    preferredCameraDevice: CameraDevice.front,
    maxWidth: 1024,
    maxHeight: 1024,
    imageQuality: 90,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return compute(shrinkPhoto, bytes);
}

/// The photo the right way up as a JPEG of at most 512 px on its long side (about 40 KB), whatever
/// came in. Throws a FormatException when the file is not a photo.
Uint8List shrinkPhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('not_a_photo');
  var photo = img.bakeOrientation(decoded);
  const side = 512;
  if (photo.width > side || photo.height > side) {
    photo = photo.width >= photo.height ? img.copyResize(photo, width: side) : img.copyResize(photo, height: side);
  }
  return Uint8List.fromList(img.encodeJpg(photo, quality: 82));
}

/// A person's avatar with their profile photo when they have one: by staff id, or by name where only
/// a name is at hand (names in the team are not shared). [me] draws the dark green one.
class PersonAvatar extends ConsumerWidget {
  const PersonAvatar({super.key, this.staffId, required this.name, this.size = ArkaAvatarSize.md, this.me = false, this.diameter, this.fontSize});

  final String? staffId;
  final String name;
  final ArkaAvatarSize size;
  final bool me;
  final double? diameter;
  final double? fontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(staffPhotosProvider).valueOrNull ?? StaffPhotos.none;
    final url = photos.of(staffId: staffId, name: name);
    final shown = name.isEmpty ? '?' : name;
    return me
        ? ArkaAvatar.me(shown, size: size, diameter: diameter, fontSize: fontSize, photoUrl: url)
        : ArkaAvatar(shown, size: size, diameter: diameter, fontSize: fontSize, photoUrl: url);
  }
}

/// The big avatar of a profile with the gold camera button at its corner, which opens the photo sheet.
/// Without [person] (or when the photo may not be changed) it is the avatar alone.
class ProfilePhoto extends ConsumerWidget {
  const ProfilePhoto({super.key, required this.name, this.person, this.me = false, this.canChange = false, this.diameter = 96});

  final String name;
  final Person? person;
  final bool me;
  final bool canChange;
  final double diameter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = PersonAvatar(staffId: person?.id, name: name, me: me, diameter: diameter, fontSize: diameter / 3);
    if (!canChange || person == null) return avatar;
    // the camera button is 36 px on the 96 px profile photo, smaller on a smaller one
    final button = diameter >= 90 ? 36.0 : 28.0;
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(clipBehavior: Clip.none, children: [
        avatar,
        Positioned(
          right: -2,
          bottom: -2,
          child: Semantics(
            button: true,
            label: 'Change photo',
            child: Material(
              color: ArkaColors.gold,
              shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 3)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => changePhotoFor(context, ref, person!, mine: me),
                child: SizedBox(width: button, height: button, child: Icon(ArkaIcons.camera, size: button * 0.44, color: ArkaColors.ink)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The photo sheet: take one (on the phone), choose one, or take it off; then it is saved at once.
Future<void> changePhotoFor(BuildContext context, WidgetRef ref, Person person, {required bool mine}) async {
  final repo = ref.read(peopleRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showArkaSheet<String>(
    context,
    builder: (sheet) => ArkaSheet(
      title: 'Profile photo',
      subtitle: mine ? 'Your team and your customers will see it.' : '${person.name}\'s team and customers will see it.',
      children: [
        const ArkaGap(14),
        ArkaGroup(children: [
          if (canTakePhoto)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.green),
              title: 'Take a photo',
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.blue),
            title: canTakePhoto ? 'Choose from the gallery' : 'Choose a photo',
            onTap: () => Navigator.pop(sheet, 'gallery'),
          ),
          if (person.photoPath != null)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
              title: 'Take the photo off',
              titleStyle: ArkaType.title.copyWith(color: ArkaColors.late),
              onTap: () => Navigator.pop(sheet, 'remove'),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
        ),
      ],
    ),
  );
  if (choice == null) return;
  try {
    if (choice == 'remove') {
      await repo.removePhoto(person);
      refreshPeople(container);
      messenger.showSnackBar(const SnackBar(content: Text('Photo taken off.')));
      return;
    }
    final jpeg = await pickProfilePhoto(camera: choice == 'camera');
    if (jpeg == null) return;
    messenger.showSnackBar(const SnackBar(content: Text('Saving the photo.'), duration: Duration(seconds: 2)));
    await repo.setPhoto(person, jpeg);
    refreshPeople(container);
    messenger.showSnackBar(const SnackBar(content: Text('Photo saved.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
  }
}
