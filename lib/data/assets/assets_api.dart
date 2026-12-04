import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api/residents_api.dart' show ApiException;
import 'asset.dart';

/// Assets, their problems and servicing (`public.assets`,
/// `public.asset_issues`, `public.asset_services`). Tags, who did what and
/// the next service date are worked out by the database.
class AssetsApi {
  AssetsApi({SupabaseClient? client}) : _client = client;

  SupabaseClient? _client;
  SupabaseClient get _db => _client ??= Supabase.instance.client;

  static const _photos = 'asset-photos';

  Never _fail(Object e, String fallback) {
    if (e is ApiException) throw e;
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException')) {
      throw ApiException('Can’t reach the server. Check the internet and try again.');
    }
    if (e is PostgrestException) {
      if (e.code == 'P0001') throw ApiException(e.message);
      if (e.code == '42501') {
        throw ApiException('Only an admin or a manager can change this.');
      }
      if (e.code == '23514') {
        throw ApiException('Check the name, numbers and phone number.');
      }
    }
    if (e is StorageException) {
      throw ApiException('Couldn’t upload the photo. Try a smaller one.');
    }
    throw ApiException(fallback);
  }

  static DateTime? _t(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();
  static DateTime? _d(Object? v) => v == null ? null : DateTime.parse(v as String);
  static String? _day(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String? _blank(String s) => s.trim().isEmpty ? null : s.trim();

  AssetIssue _issue(Map<String, dynamic> r) => AssetIssue(
        id: r['id'] as String,
        assetId: r['asset_id'] as String,
        problem: r['problem'] as String,
        urgency: IssueUrgency.from(r['urgency']),
        status: IssueStatus.from(r['status']),
        photoPath: r['photo_path'] as String?,
        reportedBy: r['reported_by'] as String?,
        reportedName: r['reported_name'] as String? ?? '',
        reportedAt: _t(r['reported_at'])!,
        assignedTo: r['assigned_to'] as String? ?? '',
        cost: r['cost'] as num?,
        resolvedNote: r['resolved_note'] as String? ?? '',
        resolvedBy: r['resolved_by'] as String?,
        resolvedAt: _t(r['resolved_at']),
      );

  AssetService _service(Map<String, dynamic> r) => AssetService(
        id: r['id'] as String,
        assetId: r['asset_id'] as String,
        doneOn: _d(r['done_on'])!,
        kind: ServiceKind.from(r['kind']),
        doneBy: r['done_by'] as String? ?? '',
        cost: r['cost'] as num?,
        note: r['note'] as String? ?? '',
        createdBy: r['created_by'] as String?,
      );

  Asset _asset(Map<String, dynamic> r) {
    final issues = [
      for (final i in (r['asset_issues'] as List? ?? const []).cast<Map<String, dynamic>>())
        _issue(i)
    ]..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    final services = [
      for (final s in (r['asset_services'] as List? ?? const []).cast<Map<String, dynamic>>())
        _service(s)
    ]..sort((a, b) => b.doneOn.compareTo(a.doneOn));
    return Asset(
      id: r['id'] as String,
      tag: r['tag'] as String,
      name: r['name'] as String,
      category: AssetCategory.from(r['category']),
      brand: r['brand'] as String? ?? '',
      model: r['model'] as String? ?? '',
      serialNo: r['serial_no'] as String? ?? '',
      roomId: r['room_id'] as String?,
      roomLabel: r['room_label'] as String? ?? '',
      place: r['place'] as String? ?? '',
      quantity: (r['quantity'] as num?)?.toInt() ?? 1,
      condition: AssetCondition.from(r['condition']),
      purchasedOn: _d(r['purchased_on']),
      cost: r['cost'] as num?,
      vendor: r['vendor'] as String? ?? '',
      vendorPhone: r['vendor_phone'] as String? ?? '',
      warrantyUntil: _d(r['warranty_until']),
      serviceEveryMonths: (r['service_every_months'] as num?)?.toInt(),
      lastServiceOn: _d(r['last_service_on']),
      nextServiceOn: _d(r['next_service_on']),
      photoPath: r['photo_path'] as String?,
      notes: r['notes'] as String? ?? '',
      disposedOn: _d(r['disposed_on']),
      disposedReason: r['disposed_reason'] as String? ?? '',
      createdBy: r['created_by'] as String?,
      createdAt: _t(r['created_at']),
      updatedBy: r['updated_by'] as String?,
      updatedAt: _t(r['updated_at']),
      issues: issues,
      services: services,
    );
  }

  static const _select = '*, asset_issues(*), asset_services(*)';

  /// Everything, with problems and servicing, photos linked.
  Future<List<Asset>> list() async {
    try {
      final rows = await _db.from('assets').select(_select).order('name');
      final list = [for (final r in rows) _asset(r)];
      return _withPhotos(list);
    } catch (e) {
      _fail(e, 'Couldn’t load the assets.');
    }
  }

  Future<List<Asset>> _withPhotos(List<Asset> list) async {
    final paths = <String>[
      for (final a in list) ...[
        ?a.photoPath,
        for (final i in a.issues) ?i.photoPath,
      ]
    ];
    final links = await _links(paths);
    if (links.isEmpty) return list;
    return [
      for (final a in list)
        a.copyWith(
          photoUrl: links[a.photoPath],
          issues: [
            for (final i in a.issues)
              i.photoPath == null ? i : i.copyWith(photoUrl: links[i.photoPath])
          ],
        )
    ];
  }

  Future<Map<String, String>> _links(List<String> paths) async {
    if (paths.isEmpty) return const {};
    try {
      final res = await _db.storage.from(_photos).createSignedUrlsResult(paths, 60 * 60 * 24 * 7);
      return {for (final r in res.whereType<SignedUrlSuccess>()) r.path: r.signedUrl};
    } catch (_) {
      return const {}; // icons are better than no list
    }
  }

  Future<String> _upload(String folder, XFile file) async {
    final name = file.name.toLowerCase();
    final ext = name.endsWith('.png') ? 'png' : name.endsWith('.webp') ? 'webp' : 'jpg';
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _db.storage.from(_photos).uploadBinary(
          path,
          await file.readAsBytes(),
          fileOptions: FileOptions(contentType: ext == 'jpg' ? 'image/jpeg' : 'image/$ext'),
        );
    return path;
  }

  Map<String, dynamic> _row(Asset a) => {
        'name': a.name.trim(),
        'category': a.category.db,
        'brand': _blank(a.brand),
        'model': _blank(a.model),
        'serial_no': _blank(a.serialNo),
        'room_id': a.roomId,
        'place': _blank(a.place),
        'quantity': a.quantity,
        'condition': a.condition.db,
        'purchased_on': _day(a.purchasedOn),
        'cost': a.cost,
        'vendor': _blank(a.vendor),
        'vendor_phone': _blank(a.vendorPhone),
        'warranty_until': _day(a.warrantyUntil),
        'service_every_months': a.serviceEveryMonths,
        'notes': _blank(a.notes),
        'disposed_reason': _blank(a.disposedReason),
      };

  /// Adds or changes an asset. A new [photo] replaces the old one;
  /// [removePhoto] takes it away. Returns the id.
  Future<String> save(Asset a, {XFile? photo, bool removePhoto = false}) async {
    try {
      final row = _row(a);
      final String id;
      if (a.isNew) {
        final r = await _db.from('assets').insert(row).select('id').single();
        id = r['id'] as String;
      } else {
        await _db.from('assets').update(row).eq('id', a.id);
        id = a.id;
      }
      if (photo != null || removePhoto) {
        final path = photo == null ? null : await _upload('assets/$id', photo);
        await _db.from('assets').update({'photo_path': path}).eq('id', id);
        final old = a.photoPath;
        if (old != null && old != path) {
          await _db.storage.from(_photos).remove([old]).catchError((_) => <FileObject>[]);
        }
      }
      return id;
    } catch (e) {
      _fail(e, 'Couldn’t save it. Please try again.');
    }
  }

  Future<void> setCondition(String id, AssetCondition c, {String reason = ''}) async {
    try {
      await _db.from('assets').update({
        'condition': c.db,
        if (c == AssetCondition.disposed) 'disposed_reason': _blank(reason),
      }).eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t change it.');
    }
  }

  Future<void> move(String id, {String? roomId, String place = ''}) async {
    try {
      await _db.from('assets').update({'room_id': roomId, 'place': _blank(place)}).eq('id', id);
    } catch (e) {
      _fail(e, 'Couldn’t move it.');
    }
  }

  Future<void> remove(Asset a) async {
    try {
      await _db.from('assets').delete().eq('id', a.id);
      final paths = [?a.photoPath, for (final i in a.issues) ?i.photoPath];
      if (paths.isNotEmpty) {
        await _db.storage.from(_photos).remove(paths).catchError((_) => <FileObject>[]);
      }
    } catch (e) {
      if (e is PostgrestException && e.code == '42501') {
        throw ApiException('Only the Super Admin can remove an asset. Mark it disposed instead.');
      }
      _fail(e, 'Couldn’t remove it.');
    }
  }

  // ----------------------------------------------------------- Problems

  /// Anyone signed in can report a problem.
  Future<void> report(String assetId,
      {required String problem, required IssueUrgency urgency, XFile? photo}) async {
    try {
      final path = photo == null
          ? null
          : await _upload('issues/$assetId', photo);
      await _db.from('asset_issues').insert({
        'asset_id': assetId,
        'problem': problem.trim(),
        'urgency': urgency.db,
        'photo_path': path,
      });
    } catch (e) {
      _fail(e, 'Couldn’t send the report. Please try again.');
    }
  }

  Future<void> updateIssue(AssetIssue i,
      {required IssueStatus status,
      String assignedTo = '',
      num? cost,
      String note = '',
      IssueUrgency? urgency}) async {
    try {
      await _db.from('asset_issues').update({
        'status': status.db,
        'assigned_to': _blank(assignedTo),
        'cost': cost,
        'resolved_note': _blank(note),
        'urgency': (urgency ?? i.urgency).db,
      }).eq('id', i.id);
    } catch (e) {
      _fail(e, 'Couldn’t update the problem.');
    }
  }

  Future<void> removeIssue(AssetIssue i) async {
    try {
      await _db.from('asset_issues').delete().eq('id', i.id);
      if (i.photoPath != null) {
        await _db.storage.from(_photos).remove([i.photoPath!]).catchError((_) => <FileObject>[]);
      }
    } catch (e) {
      _fail(e, 'Couldn’t take the report back.');
    }
  }

  // ----------------------------------------------------------- Servicing

  Future<void> logService(String assetId,
      {required DateTime doneOn,
      required ServiceKind kind,
      String doneBy = '',
      num? cost,
      String note = ''}) async {
    try {
      await _db.from('asset_services').insert({
        'asset_id': assetId,
        'done_on': _day(doneOn),
        'kind': kind.db,
        'done_by': _blank(doneBy),
        'cost': cost,
        'note': _blank(note),
      });
    } catch (e) {
      _fail(e, 'Couldn’t save the service.');
    }
  }

  Future<void> removeService(AssetService s) async {
    try {
      await _db.from('asset_services').delete().eq('id', s.id);
    } catch (e) {
      _fail(e, 'Couldn’t remove it.');
    }
  }

  RealtimeChannel watch(void Function() onChange) {
    final ch = _db.channel('assets-live');
    for (final table in ['assets', 'asset_issues', 'asset_services']) {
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
