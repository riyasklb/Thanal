import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'donor.dart';
import 'guest_visit.dart';
import 'special_visit.dart';

/// Guests at the gate, donations and donor profiles on Supabase
/// (`guest_visits`, `donors`). Visitor pass numbers and receipt numbers are
/// given by the database, so two phones never hand out the same one.
/// Who can see what is enforced there too (nurses see visits but not donor
/// profiles).
class GuestsApi {
  GuestsApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  // ------------------------------------------------------------- Mapping

  /// `inHouse` → `in_house`.
  static String _snake(String camel) => camel.replaceAllMapped(
      RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  static T _enum<T extends Enum>(List<T> values, Object? key, T fallback) =>
      values.where((v) => _snake(v.name) == key).firstOrNull ?? fallback;

  static T? _maybe<T extends Enum>(List<T> values, Object? key) =>
      key == null ? null : values.where((v) => _snake(v.name) == key).firstOrNull;

  static DateTime? _time(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  static String? _iso(DateTime? d) => d?.toUtc().toIso8601String();

  static List<String> _strings(Object? v) =>
      [for (final x in (v as List? ?? const [])) '$x'];

  GuestVisit _visit(Map<String, dynamic> r) {
    final created = _time(r['created_at']) ?? DateTime.now();
    final status =
        _enum(GuestStatus.values, r['status'], GuestStatus.expected);
    final checkIn = _time(r['check_in']);
    final checkOut = _time(r['check_out']);
    final done = status == GuestStatus.done;
    return GuestVisit(
      id: '${r['id']}',
      passNo: r['pass_no'] as int? ?? 0,
      name: r['name'] as String? ?? '',
      phone: r['phone'] as String? ?? '',
      organisation: r['organisation'] as String? ?? '',
      groupSize: r['group_size'] as int? ?? 1,
      purpose: _enum(GuestPurpose.values, r['purpose'], GuestPurpose.enquiry),
      status: status,
      expectedAt: _time(r['expected_at']),
      // Lists sort by these, so finished records always have them.
      checkIn: checkIn ??
          (done || status == GuestStatus.inHouse ? created : null),
      checkOut: checkOut ?? (done ? (checkIn ?? created) : null),
      occasion: r['occasion'] as String? ?? '',
      meal: _maybe(MealSlot.values, r['meal']),
      servings: r['servings'] as int? ?? 0,
      items: _strings(r['items']),
      amount: r['amount'] as int? ?? 0,
      payMode: _maybe(PayMode.values, r['pay_mode']),
      receiptNo: r['receipt_no'] as String? ?? '',
      activity: r['activity'] as String? ?? '',
      escort: r['escort'] as String? ?? '',
      photoConsent: r['photo_consent'] as bool? ?? false,
      notes: r['notes'] as String? ?? '',
      thanked: r['thanked'] as bool? ?? false,
      donorId: r['donor_id'] == null ? null : '${r['donor_id']}',
      inPerson: r['in_person'] as bool? ?? true,
      reference: r['reference'] as String? ?? '',
      by: r['created_by'] as String?,
      checkedInBy: r['checked_in_by'] as String?,
      checkedOutBy: r['checked_out_by'] as String?,
      receivedBy: r['received_by'] as String?,
      autoCheckedOut: r['auto_checked_out'] as bool? ?? false,
    );
  }

  // ------------------------------------------------------ auto check-out

  /// Hours after which visitors are checked out automatically (null = off).
  Future<int?> autoCheckoutHours() async {
    final row = await _db
        .from('house_settings')
        .select('auto_checkout_hours')
        .eq('id', 1)
        .maybeSingle();
    return row == null ? 4 : row['auto_checkout_hours'] as int?;
  }

  Future<void> setAutoCheckoutHours(int? hours) async {
    try {
      await _db
          .from('house_settings')
          .update({'auto_checkout_hours': hours}).eq('id', 1);
    } catch (_) {
      throw 'Couldn’t save. Only managers can change this.';
    }
  }

  /// Checks out anyone past the limit now (the server also does this every
  /// 5 minutes). Returns how many were checked out.
  Future<int> runAutoCheckOut() async {
    final r = await _db.rpc('run_auto_check_out');
    if (r is Map) {
      return ((r['guests'] as num?) ?? 0).toInt() +
          ((r['family'] as num?) ?? 0).toInt();
    }
    return 0;
  }

  /// Fields a new record carries (status, numbers and times are set by
  /// each action and by the database).
  Map<String, dynamic> _details(GuestVisit g) => {
        'name': g.name.trim(),
        'phone': g.phone.trim(),
        'organisation': g.organisation.trim(),
        'group_size': g.groupSize < 1 ? 1 : g.groupSize,
        'purpose': _snake(g.purpose.name),
        'occasion': g.occasion.trim(),
        'meal': g.meal == null ? null : _snake(g.meal!.name),
        'servings': g.servings,
        'items': g.items,
        'amount': g.amount,
        'pay_mode': g.payMode == null ? null : _snake(g.payMode!.name),
        'activity': g.activity.trim(),
        'notes': g.notes.trim(),
        'donor_id': g.donorId == null ? null : int.tryParse(g.donorId!),
      };

  Donor _donor(Map<String, dynamic> r) => Donor(
        id: '${r['id']}',
        name: r['name'] as String? ?? '',
        kind: _enum(DonorKind.values, r['kind'], DonorKind.person),
        since: r['since'] == null
            ? DateTime.now()
            : DateTime.parse(r['since'] as String),
        phone: r['phone'] as String? ?? '',
        organisation: r['organisation'] as String? ?? '',
        place: r['place'] as String? ?? '',
        email: r['email'] as String? ?? '',
        tags: _strings(r['tags']),
        remember: [
          for (final x in (r['remember'] as List? ?? const []))
            if (x is Map)
              RememberDate(
                label: '${x['label'] ?? ''}',
                month: (x['month'] as num?)?.toInt() ?? 1,
                day: (x['day'] as num?)?.toInt() ?? 1,
              ),
        ],
        notes: r['notes'] as String? ?? '',
        okToContact: r['ok_to_contact'] as bool? ?? true,
        anonymous: r['anonymous'] as bool? ?? false,
        storyOk: r['story_ok'] as bool? ?? false,
        storyReasons: _strings(r['story_reasons']),
        storyWords: r['story_words'] as String? ?? '',
        heardVia: r['heard_via'] as String? ?? '',
        caresFor: _strings(r['cares_for']),
        storyAt: _time(r['story_at']),
        photoPath: r['photo_path'] as String?,
        gender: VisitorGender.from(r['gender']),
        birthday: YearlyDay.from(r['birth_day'], r['birth_month'], r['birth_year']),
        anniversary: YearlyDay.from(
            r['anniversary_day'], r['anniversary_month'], r['anniversary_year']),
        whatsapp: r['whatsapp'] as String? ?? '',
        altPhone: r['alt_phone'] as String? ?? '',
        address: r['address'] as String? ?? '',
        occupation: r['occupation'] as String? ?? '',
        languages: _strings(r['languages']),
        preferredContact: ContactWay.from(r['preferred_contact']),
        skills: _strings(r['skills']),
        family: [
          for (final x in (r['family'] as List? ?? const []))
            if (x is Map) FamilyMember.fromJson(x),
        ],
      );

  Map<String, dynamic> _donorRow(Donor d) => {
        'name': d.name.trim(),
        'kind': d.kind.name,
        'phone': d.phone.trim(),
        'organisation': d.organisation.trim(),
        'place': d.place.trim(),
        'email': d.email.trim(),
        'tags': d.tags,
        'remember': [
          for (final m in d.remember)
            {'label': m.label, 'month': m.month, 'day': m.day}
        ],
        'notes': d.notes.trim(),
        'ok_to_contact': d.okToContact,
        'anonymous': d.anonymous,
        // Their reasons are kept only with their OK.
        'story_ok': d.storyOk,
        'story_reasons': d.storyOk ? d.storyReasons : const <String>[],
        'story_words': d.storyOk ? d.storyWords.trim() : '',
        'heard_via': d.heardVia,
        'cares_for': d.caresFor,
        'story_at': _iso(d.storyAt),
        'gender': d.gender.db,
        'birth_day': d.birthday?.day,
        'birth_month': d.birthday?.month,
        'birth_year': d.birthday?.year,
        'anniversary_day': d.anniversary?.day,
        'anniversary_month': d.anniversary?.month,
        'anniversary_year': d.anniversary?.year,
        'whatsapp': d.whatsapp == d.phone ? '' : d.whatsapp.trim(),
        'alt_phone': d.altPhone.trim(),
        'address': d.address.trim(),
        'occupation': d.occupation.trim(),
        'languages': d.languages,
        'preferred_contact': d.preferredContact.db,
        'skills': d.skills,
        'family': [for (final f in d.family) f.toJson()],
      };

  // ------------------------------------------------------------- Errors

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException')) {
      throw ApiException(
          'Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      if (e.code == '42501') {
        throw ApiException('Your role can’t make this change.');
      }
      if (e.code == '23514') {
        throw ApiException('Please check the phone number and the details.');
      }
    }
    throw ApiException(fallback);
  }

  Future<GuestVisit> _insert(Map<String, dynamic> row, String fallback) async {
    try {
      return _visit(
          await _db.from('guest_visits').insert(row).select().single());
    } catch (e) {
      _fail(e, fallback);
    }
  }

  Future<GuestVisit> _update(
      String id, Map<String, dynamic> row, String fallback) async {
    try {
      return _visit(await _db
          .from('guest_visits')
          .update(row)
          .eq('id', int.parse(id))
          .select()
          .single());
    } catch (e) {
      _fail(e, fallback);
    }
  }

  void _checkPhone(String phone) {
    if (phone.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(phone)) {
      throw ApiException('Phone should be 10 digits.');
    }
  }

  // --------------------------------------------------------- Guest visits

  Future<List<GuestVisit>> list() async {
    try {
      final rows = await _db
          .from('guest_visits')
          .select()
          .order('created_at', ascending: false)
          .limit(5000);
      return [for (final r in rows) _visit(r)];
    } catch (e) {
      _fail(e, 'Couldn’t load the visitors.');
    }
  }

  /// A booking for later.
  Future<GuestVisit> book(GuestVisit g) async {
    if (g.expectedAt == null) throw ApiException('Choose a date and time.');
    if (g.expectedAt!
        .isBefore(DateTime.now().subtract(const Duration(hours: 1)))) {
      throw ApiException('That time has already passed.');
    }
    _checkPhone(g.phone);
    return _insert({
      ..._details(g),
      'status': 'expected',
      'expected_at': _iso(g.expectedAt),
    }, 'Couldn’t save the booking. Please try again.');
  }

  /// Someone at the gate now: the database gives the pass number.
  Future<GuestVisit> walkIn(GuestVisit g) async {
    _checkPhone(g.phone);
    return _insert({
      ..._details(g),
      'status': 'in_house',
      'check_in': _iso(DateTime.now()),
      'escort': g.escort.trim(),
      'photo_consent': g.photoConsent,
    }, 'Couldn’t check them in. Please try again.');
  }

  /// A booked guest has arrived.
  Future<GuestVisit> arrive(String id,
          {required String escort, required bool photoConsent}) =>
      _update(id, {
        'status': 'in_house',
        'check_in': _iso(DateTime.now()),
        'escort': escort.trim(),
        'photo_consent': photoConsent,
      }, 'Couldn’t check them in. Please try again.');

  /// Leaving: what was actually given. Money gets a receipt number.
  Future<GuestVisit> checkOut(
    String id, {
    List<String>? items,
    int? amount,
    PayMode? payMode,
    int? servings,
    String notes = '',
  }) async {
    if (amount != null && amount < 0) {
      throw ApiException('Amount can’t be negative.');
    }
    final current = await _one(id);
    if (current.status != GuestStatus.inHouse) {
      throw ApiException('${current.who} is not checked in.');
    }
    return _update(id, {
      'status': 'done',
      'check_out': _iso(DateTime.now()),
      'items': ?items,
      'amount': ?amount,
      if (payMode != null) 'pay_mode': _snake(payMode.name),
      'servings': ?servings,
      'notes': [current.notes, notes]
          .where((n) => n.trim().isNotEmpty)
          .join(' · '),
    }, 'Couldn’t check them out. Please try again.');
  }

  Future<GuestVisit> cancel(String id) => _update(
      id, {'status': 'cancelled'}, 'Couldn’t cancel. Please try again.');

  Future<GuestVisit> markThanked(String id) =>
      _update(id, {'thanked': true}, 'Couldn’t save. Please try again.');

  /// A gift that arrived without a visit (UPI, bank, cheque, delivery).
  Future<GuestVisit> recordGift(GuestVisit g) async {
    final money = g.purpose == GuestPurpose.donateMoney ||
        g.purpose == GuestPurpose.sponsorMeal;
    if (money && g.amount <= 0) {
      throw ApiException('Enter the amount received.');
    }
    if (g.purpose == GuestPurpose.donateItems && g.items.isEmpty) {
      throw ApiException('Add what was received.');
    }
    _checkPhone(g.phone);
    final at = g.checkIn ?? DateTime.now();
    final anonymous = g.name.trim().isEmpty && g.organisation.trim().isEmpty;
    return _insert({
      ..._details(g),
      if (anonymous) 'name': 'Anonymous well-wisher',
      if (g.amount <= 0) 'pay_mode': null,
      'status': 'done',
      'in_person': false,
      'check_in': _iso(at),
      'check_out': _iso(at),
      'reference': g.reference.trim(),
    }, 'Couldn’t record the donation. Please try again.');
  }

  Future<GuestVisit> linkDonor(String visitId, String donorId) =>
      _update(visitId, {'donor_id': int.parse(donorId)},
          'Couldn’t link the profile. Please try again.');

  Future<GuestVisit> _one(String id) async {
    try {
      return _visit(await _db
          .from('guest_visits')
          .select()
          .eq('id', int.parse(id))
          .single());
    } catch (e) {
      _fail(e, 'Visit not found.');
    }
  }

  // ---------------------------------------------------------------- Donors

  /// Donors who came today on their birthday or another special day —
  /// every login can see this short list.
  Future<List<SpecialVisit>> specialToday() async {
    try {
      final rows = await _db.rpc('donors_here_today') as List;
      return [for (final r in rows.cast<Map<String, dynamic>>()) SpecialVisit.fromRow(r)];
    } catch (_) {
      return const [];
    }
  }

  /// Empty for roles that can't see donor profiles (nurses).
  Future<List<Donor>> listDonors() async {
    try {
      final rows = await _db.from('donors').select().order('name', ascending: true);
      final list = [for (final r in rows) _donor(r)];
      final links = await _photoLinks(
          list.map((d) => d.photoPath).whereType<String>().toList());
      return [
        for (final d in list)
          d.photoPath == null ? d : d.copyWith(photoUrl: links[d.photoPath])
      ];
    } catch (e) {
      _fail(e, 'Couldn’t load the donor profiles.');
    }
  }

  /// New profile, or changes to one. One profile per phone number.
  Future<Donor> saveDonor(Donor d) async {
    if (d.name.trim().length < 2 && d.organisation.trim().length < 2) {
      throw ApiException('Enter a name.');
    }
    _checkPhone(d.phone);
    try {
      if (d.phone.isNotEmpty) {
        final clash = await _db
            .from('donors')
            .select('id, name, organisation')
            .eq('phone', d.phone)
            .maybeSingle();
        if (clash != null && '${clash['id']}' != d.id) {
          final who = (clash['organisation'] as String?)?.isNotEmpty == true
              ? clash['organisation']
              : clash['name'];
          throw ApiException('$who already has a profile with this phone.');
        }
      }
      final row = d.id.isEmpty
          ? await _db.from('donors').insert(_donorRow(d)).select().single()
          : await _db
              .from('donors')
              .update(_donorRow(d))
              .eq('id', int.parse(d.id))
              .select()
              .single();
      final saved = _donor(row);
      if (saved.photoPath == null) return saved;
      final links = await _photoLinks([saved.photoPath!]);
      return saved.copyWith(photoUrl: links[saved.photoPath]);
    } catch (e) {
      _fail(e, 'Couldn’t save the profile. Please try again.');
    }
  }

  // ----------------------------------------------------------- Photos

  static const _photos = 'visitor-photos';

  Future<Map<String, String>> _photoLinks(List<String> paths) async {
    if (paths.isEmpty) return const {};
    try {
      final res = await _db.storage
          .from(_photos)
          .createSignedUrlsResult(paths, 60 * 60 * 24 * 7);
      return {for (final r in res.whereType<SignedUrlSuccess>()) r.path: r.signedUrl};
    } catch (_) {
      return const {}; // initials are better than no list
    }
  }

  /// Puts a new photo on a saved profile (the old one is removed).
  Future<Donor> setDonorPhoto(Donor d, XFile? file) async {
    try {
      String? path;
      if (file != null) {
        final name = file.name.toLowerCase();
        final ext = name.endsWith('.png') ? 'png' : name.endsWith('.webp') ? 'webp' : 'jpg';
        path = '${d.id}/${DateTime.now().millisecondsSinceEpoch}.$ext';
        await _db.storage.from(_photos).uploadBinary(
              path,
              await file.readAsBytes(),
              fileOptions: FileOptions(
                  contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext', upsert: true),
            );
      }
      final row = await _db
          .from('donors')
          .update({'photo_path': path})
          .eq('id', int.parse(d.id))
          .select()
          .single();
      final old = d.photoPath;
      if (old != null && old != path) {
        _db.storage.from(_photos).remove([old]).catchError((_) => <FileObject>[]);
      }
      final saved = _donor(row);
      if (path == null) return saved;
      final links = await _photoLinks([path]);
      return saved.copyWith(photoUrl: links[path]);
    } catch (e) {
      _fail(e, 'Couldn’t save the photo. Please try again.');
    }
  }

  // ------------------------------------------------------------- Live

  /// Calls [onChange] when another phone checks someone in or out, records
  /// a donation or edits a donor. Returns the channel to close on sign-out.
  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('gate');
    for (final table in ['guest_visits', 'donors']) {
      ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        callback: (_) => onChange(),
      );
    }
    return ch..subscribe();
  }

  Future<void> unwatch(RealtimeChannel ch) => _db.removeChannel(ch);
}
