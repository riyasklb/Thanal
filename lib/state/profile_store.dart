import 'package:flutter/foundation.dart';

import '../data/profile/my_profile.dart';
import '../data/profile/profile_api.dart';

/// The signed-in person's own profile. Loaded after sign-in, cleared on
/// sign-out.
class ProfileStore extends ChangeNotifier {
  ProfileStore({ProfileApi? api}) : api = api ?? ProfileApi();

  final ProfileApi api;

  String? _userId;
  MyProfile profile = MyProfile.empty;
  bool loaded = false;
  String? error;

  /// Called with a short note after each save (activity log).
  void Function(String action, [String detail])? audit;

  /// Called when the photo changes, so the signed-in account shows it.
  void Function(String? photoUrl)? onPhoto;

  Future<void> start(String userId) async {
    _userId = userId;
    await load();
  }

  Future<void> load() async {
    final id = _userId;
    if (id == null) return;
    try {
      profile = await api.mine(id);
      error = null;
      loaded = true;
      onPhoto?.call(profile.photoUrl);
    } catch (e) {
      error = '$e';
    }
    notifyListeners();
  }

  void clear() {
    _userId = null;
    profile = MyProfile.empty;
    loaded = false;
    error = null;
    notifyListeners();
  }

  /// Saves [next]. [newPhotoFile] is a photo picked on this phone;
  /// [removePhoto] takes the current photo away.
  Future<void> save(MyProfile next,
      {String? newPhotoFile, bool removePhoto = false}) async {
    final id = _userId;
    if (id == null) throw 'Please sign in again.';
    final old = profile;
    var p = next;
    if (newPhotoFile != null) {
      final path = await api.uploadPhoto(id, newPhotoFile);
      p = p.copyWith(photoPath: () => path, photoUrl: () => null);
    } else if (removePhoto) {
      p = p.copyWith(photoPath: () => null, photoUrl: () => null);
    }
    profile = await api.save(id, p);
    loaded = true;
    if (old.photoPath != profile.photoPath) {
      api.forget(old.photoPath);
      onPhoto?.call(profile.photoUrl);
    }
    audit?.call('Updated their profile', _changes(old, profile));
    notifyListeners();
  }

  /// "photo, emergency contact" — what changed, without the details.
  static String _changes(MyProfile a, MyProfile b) {
    final parts = [
      if (a.photoPath != b.photoPath) 'photo',
      if (a.preferredName != b.preferredName) 'name to use',
      if (a.emergencyName != b.emergencyName ||
          a.emergencyPhone != b.emergencyPhone ||
          a.emergencyRelation != b.emergencyRelation)
        'emergency contact',
      if (a.email != b.email || a.whatsapp != b.whatsapp) 'contact',
      if (a.address != b.address) 'address',
      if (a.dateOfBirth != b.dateOfBirth) 'date of birth',
      if (a.shareBirthday != b.shareBirthday) 'birthday sharing',
      if (a.bloodGroup != b.bloodGroup) 'blood group',
      if (!listEquals(a.languages, b.languages)) 'languages',
      if (a.qualification != b.qualification ||
          a.registrationNo != b.registrationNo)
        'qualification',
    ];
    return parts.join(', ');
  }
}
