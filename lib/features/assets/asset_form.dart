import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/toast.dart';
import '../../core/widgets/when_picker.dart';
import '../../data/assets/asset.dart';
import '../../state/app_scope.dart';
import 'asset_parts.dart';
import 'asset_sheets.dart';

/// Add a thing, or change one. Returns its id when saved.
Future<String?> showAssetForm(BuildContext context,
        {Asset? existing, String? roomId, AssetCategory? category}) =>
    showAppSheet<String>(
      context,
      title: existing == null ? 'Add an asset' : 'Change ${existing.name}',
      subtitle: existing == null
          ? 'Furniture, appliances, electronics — anything worth keeping track of'
          : existing.tag,
      builder: (s) => _AssetForm(
        existing: existing ??
            Asset.blank(category: category ?? AssetCategory.furniture, roomId: roomId),
      ),
    );

class _AssetForm extends StatefulWidget {
  const _AssetForm({required this.existing});

  final Asset existing;

  @override
  State<_AssetForm> createState() => _AssetFormState();
}

class _AssetFormState extends State<_AssetForm> {
  late final Asset a = widget.existing;
  late var _category = a.category;
  late final _name = TextEditingController(text: a.name);
  late final _brand = TextEditingController(text: a.brand);
  late final _model = TextEditingController(text: a.model);
  late final _serial = TextEditingController(text: a.serialNo);
  late final _place = TextEditingController(text: a.place);
  late final _cost = TextEditingController(text: a.cost == null ? '' : a.cost!.round().toString());
  late final _vendor = TextEditingController(text: a.vendor);
  late final _phone = TextEditingController(text: a.vendorPhone);
  late final _notes = TextEditingController(text: a.notes);
  late var _qty = a.quantity;
  late String? _room = a.roomId;
  late DateTime? _bought = a.purchasedOn;
  late DateTime? _warranty = a.warrantyUntil;
  late int? _every = a.serviceEveryMonths;
  XFile? _photo;
  bool _removePhoto = false;
  bool _more = false;

  @override
  void initState() {
    super.initState();
    // Open the extra details straight away when there are some.
    _more = [a.brand, a.model, a.serialNo, a.vendor, a.notes].any((s) => s.isNotEmpty) ||
        a.purchasedOn != null ||
        a.warrantyUntil != null;
  }

  @override
  void dispose() {
    for (final c in [_name, _brand, _model, _serial, _place, _cost, _vendor, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _phoneError {
    final p = _phone.text.trim();
    if (p.isEmpty) return null;
    return RegExp(r'^[0-9+ -]{6,20}$').hasMatch(p) ? null : 'Only digits, spaces, + or -';
  }

  Future<void> _pickPhoto() async {
    final has = _photo != null || (a.photoUrl != null && !_removePhoto);
    final f = await pickAssetPhoto(context,
        canRemove: has,
        onRemove: () => setState(() {
              _photo = null;
              _removePhoto = true;
            }));
    if (f != null && mounted) {
      setState(() {
        _photo = f;
        _removePhoto = false;
      });
    }
  }

  Future<DateTime?> _date(DateTime? initial, {required bool future, required String title}) {
    final now = DateTime.now();
    return pickDate(context,
        initial: initial ?? now,
        first: DateTime(now.year - 30),
        last: future ? DateTime(now.year + 15) : now,
        title: title);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final ready = _name.text.trim().isNotEmpty && _phoneError == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------ Photo + category
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _pickPhoto,
              child: _PhotoTile(
                file: _photo,
                url: _removePhoto ? null : a.photoUrl,
                category: _category,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('What kind of thing'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in AssetCategory.values)
                        ChoiceChip(
                          avatar: Icon(c.icon, size: 16, color: _category == c ? c.color : AppColors.muted),
                          label: Text(c.label),
                          selected: _category == c,
                          showCheckmark: false,
                          selectedColor: c.soft,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        AppTextField(
          label: 'Name',
          required: true,
          controller: _name,
          hint: _category.examples.isEmpty ? 'What is it?' : 'e.g. ${_category.examples.first}',
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        if (_category.examples.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final e in _category.examples)
                ActionChip(
                  label: Text(e),
                  onPressed: () => setState(() => _name.text = e),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How many', style: text.titleSmall),
                  Text('Same thing, same place — 20 chairs is one entry',
                      style: text.bodySmall?.copyWith(fontSize: 12)),
                ],
              ),
            ),
            IconButton.filledTonal(
              onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 48,
              child: Text('$_qty', textAlign: TextAlign.center, style: AppTypography.figure(22)),
            ),
            IconButton.filledTonal(
              onPressed: _qty < 9999 ? () => setState(() => _qty++) : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),

        // ------------------------------------------------ Where
        const SizedBox(height: 22),
        Text('Where is it', style: AppTypography.serif(18)),
        const SizedBox(height: 10),
        RoomPicker(
          rooms: app.rooms.rooms,
          value: _room,
          onChanged: (v) => setState(() => _room = v),
        ),
        const SizedBox(height: 14),
        PlaceField(controller: _place, suggestions: app.assets.places),

        // ------------------------------------------------ Servicing
        const SizedBox(height: 22),
        Text('Regular servicing', style: AppTypography.serif(18)),
        const SizedBox(height: 4),
        Text('Thanal reminds you when it’s due — ACs, purifiers, CCTV, fire extinguishers…',
            style: text.bodySmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (m, label) in const [
              (null, 'Not needed'),
              (1, 'Every month'),
              (3, 'Every 3 months'),
              (6, 'Every 6 months'),
              (12, 'Once a year'),
            ])
              ChoiceChip(
                label: Text(label),
                showCheckmark: false,
                selected: _every == m,
                onSelected: (_) => setState(() => _every = m),
              ),
            if (_every != null && ![1, 3, 6, 12].contains(_every))
              ChoiceChip(label: Text('Every $_every months'), selected: true, onSelected: (_) {}),
          ],
        ),

        // ------------------------------------------------ More details
        const SizedBox(height: 18),
        InkWell(
          onTap: () => setState(() => _more = !_more),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Text('Purchase & details', style: AppTypography.serif(18)),
                const SizedBox(width: 6),
                Text('optional', style: text.bodySmall),
                const Spacer(),
                AnimatedRotation(
                  turns: _more ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: const Icon(Icons.expand_more_rounded),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !_more
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: AppTextField(label: 'Brand', controller: _brand, hint: 'Usha', textCapitalization: TextCapitalization.words)),
                        const SizedBox(width: 12),
                        Expanded(child: AppTextField(label: 'Model', controller: _model, hint: '1.5 ton 3★')),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(label: 'Serial number', controller: _serial, textCapitalization: TextCapitalization.characters),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            label: 'Bought on',
                            value: _bought,
                            onTap: () async {
                              final d = await _date(_bought, future: false, title: 'When was it bought?');
                              if (d != null) setState(() => _bought = d);
                            },
                            onClear: () => setState(() => _bought = null),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'Cost (₹)',
                            controller: _cost,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                            hint: _qty > 1 ? 'For all $_qty' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _DateField(
                      label: 'Warranty until',
                      value: _warranty,
                      onTap: () async {
                        final d = await _date(_warranty ?? (_bought == null ? null : DateTime(_bought!.year + 1, _bought!.month, _bought!.day)),
                            future: true, title: 'Warranty ends on');
                        if (d != null) setState(() => _warranty = d);
                      },
                      onClear: () => setState(() => _warranty = null),
                      quick: _bought == null
                          ? null
                          : [
                              for (final y in [1, 2, 5])
                                ('$y yr${y == 1 ? '' : 's'}',
                                    DateTime(_bought!.year + y, _bought!.month, _bought!.day)),
                            ],
                      onQuick: (d) => setState(() => _warranty = d),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Shop / service company',
                      controller: _vendor,
                      hint: 'Who sold it or services it',
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Their phone',
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      prefixIcon: Icons.call_outlined,
                      error: _phoneError,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(label: 'Notes', controller: _notes, maxLines: 3, hint: 'Donated by…, AMC number…'),
                  ],
                ),
        ),
        const SizedBox(height: 24),
        AsyncButton(
          label: a.isNew ? 'Add asset' : 'Save changes',
          icon: a.isNew ? Icons.add_rounded : Icons.check_rounded,
          onPressed: !ready
              ? null
              : () async {
                  final cost = _cost.text.trim().isEmpty ? null : num.tryParse(_cost.text.trim());
                  final next = a.copyWith(
                    name: _name.text.trim(),
                    category: _category,
                    brand: _brand.text,
                    model: _model.text,
                    serialNo: _serial.text,
                    roomId: () => _room,
                    place: _place.text,
                    quantity: _qty,
                    purchasedOn: () => _bought,
                    cost: () => cost,
                    vendor: _vendor.text,
                    vendorPhone: _phone.text,
                    warrantyUntil: () => _warranty,
                    serviceEveryMonths: () => _every,
                    notes: _notes.text,
                  );
                  final store = AppScope.read(context).assets;
                  final id = await store.save(next, photo: _photo, removePhoto: _removePhoto);
                  if (!context.mounted) return;
                  Navigator.of(context).pop(id);
                  final tag = store.byId(id)?.tag;
                  showToast(
                      a.isNew ? '${next.name} is on the list${tag == null ? '' : ' as $tag'}.' : 'Changes saved.',
                      title: a.isNew ? 'Added' : 'Saved');
                },
        ),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.file, required this.url, required this.category});

  final XFile? file;
  final String? url;
  final AssetCategory category;

  @override
  Widget build(BuildContext context) {
    const size = 104.0;
    Widget inner;
    if (file != null) {
      inner = FutureBuilder(
        future: file!.readAsBytes(),
        builder: (c, s) => s.hasData
            ? Image.memory(s.data!, fit: BoxFit.cover, width: size, height: size)
            : const ColoredBox(color: AppColors.cream),
      );
    } else if (url != null) {
      inner = NetImage(url!);
    } else {
      inner = Container(
        color: category.soft,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, color: category.color, size: 34),
            const SizedBox(height: 6),
            Text('Add photo',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: category.color, fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: SizedBox(width: size, height: size, child: inner),
        ),
        Positioned(
          right: -4,
          bottom: -4,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.forest,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ivory, width: 2),
            ),
            child: const Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    required this.onClear,
    this.quick,
    this.onQuick,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final List<(String, DateTime)>? quick;
  final ValueChanged<DateTime>? onQuick;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: const BorderSide(color: AppColors.hairline),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
              child: Row(
                children: [
                  const Icon(Icons.event_outlined, size: 20, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(value == null ? 'Choose' : dayLabel(value!),
                        style: text.bodyLarge?.copyWith(
                            color: value == null ? AppColors.muted : AppColors.charcoal)),
                  ),
                  if (value != null)
                    IconButton(
                      tooltip: 'Clear',
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    )
                  else
                    const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
        if (quick != null && quick!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final (l, d) in quick!)
                ActionChip(label: Text(l), onPressed: () => onQuick?.call(d)),
            ],
          ),
        ],
      ],
    );
  }
}
