import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_sheet.dart';
import '../../core/widgets/form_fields.dart';
import '../../core/widgets/net_image.dart';
import '../../core/widgets/toast.dart';
import '../../data/auth/app_role.dart';
import '../../data/models.dart';
import '../../state/app_scope.dart';
import '../home/presentation/widgets/updates_list.dart';
import '../shared/by_line.dart';
import '../shared/page_header.dart';

// ---------------------------------------------------------------- Who may

/// Care and front-office staff post updates (the database agrees).
bool canPostUpdates(BuildContext context) =>
    AppScope.of(context).auth.role != AppRole.staff;

/// Whoever posted it, or a manager.
bool canEditUpdate(BuildContext context, HouseUpdate u) {
  final app = AppScope.of(context);
  final r = app.auth.role;
  return r == AppRole.superAdmin || r == AppRole.manager || app.team.isMe(u.by);
}

// ------------------------------------------------------------- All updates

/// "See All": every update, pinned first — the same cards as on Home.
class UpdatesScreen extends StatelessWidget {
  const UpdatesScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => const UpdatesScreen()));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final store = app.updates;
    final post = canPostUpdates(context);
    return Scaffold(
      backgroundColor: AppColors.ivory,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.forest,
          onRefresh: store.load,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics()),
                padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom + 40),
                children: [
                  PageHeader(
                    title: 'Latest Updates',
                    subtitle: !store.loaded
                        ? (store.error != null ? 'Couldn’t load updates' : 'Loading…')
                        : '${store.updates.length} ${store.updates.length == 1 ? 'update' : 'updates'}',
                    trailing: post
                        ? FilledButton.icon(
                            key: const ValueKey('post-update'),
                            onPressed: () => openUpdateForm(context),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.forest,
                              minimumSize: const Size(0, 46),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.campaign_outlined),
                            label: const Text('Post'),
                          )
                        : null,
                  ),
                  if (store.loaded && store.updates.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.gutter),
                      child: Text(
                          post
                              ? 'No updates yet. Post the first one — a health camp, a donation, news for the house.'
                              : 'No updates yet.',
                          style: Theme.of(context).textTheme.bodyMedium),
                    )
                  else
                    UpdatesList(
                      updates: store.updates,
                      onTap: (u) => showUpdate(context, u, fromList: true),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- Read more

/// The whole update, who posted it, and what can be done with it.
Future<void> showUpdate(BuildContext context, HouseUpdate update,
    {bool fromList = false}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.ivory,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    clipBehavior: Clip.antiAlias,
    builder: (sheet) => _UpdateView(id: update.id, fallback: update, fromList: fromList),
  );
}

class _UpdateView extends StatelessWidget {
  const _UpdateView({required this.id, required this.fallback, required this.fromList});
  final String id;
  final HouseUpdate fallback;
  final bool fromList;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final app = AppScope.of(context);
    // Live: an edit shows at once; if removed, the sheet closes.
    final u = app.updates.byId(id) ?? (app.updates.loaded ? null : fallback);
    if (u == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox(height: 120);
    }
    final edit = canEditUpdate(context, u);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 180,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (u.imageUrl != null) NetImage(u.imageUrl!),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xCC0F2A22)],
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  bottom: 16,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
                    decoration: BoxDecoration(
                      color: u.kind == UpdateKind.urgent
                          ? AppColors.attention
                          : Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(u.icon, size: 15, color: Colors.white),
                      const SizedBox(width: 5),
                      Text(u.pinned ? '${u.kind.label} · Pinned' : u.kind.label,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5)),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                22, 18, 22, MediaQuery.paddingOf(context).bottom + 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(u.title, style: AppTypography.serif(24, height: 1.2)),
                const SizedBox(height: 10),
                SelectableText(u.body,
                    style: text.bodyLarge?.copyWith(
                        color: AppColors.charcoal, height: 1.55)),
                const SizedBox(height: 16),
                ByLine(u.by, verb: 'Posted by', at: u.at,
                    fallback: u.by == null ? 'Gandhibhavan' : null),
                if (u.updatedBy != null) ...[
                  const SizedBox(height: 4),
                  ByLine(u.updatedBy, verb: 'Edited by', at: u.updatedAt),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (edit) ...[
                      OutlinedButton.icon(
                        onPressed: () => openUpdateForm(context, update: u),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pin(context, u),
                        icon: Icon(u.pinned ? Icons.push_pin : Icons.push_pin_outlined, size: 18),
                        label: Text(u.pinned ? 'Unpin' : 'Pin to top'),
                      ),
                      TextButton.icon(
                        onPressed: () => _remove(context, u),
                        style: TextButton.styleFrom(foregroundColor: AppColors.attention),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Remove'),
                      ),
                    ],
                    if (!fromList)
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          UpdatesScreen.open(context);
                        },
                        child: const Text('See all updates'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pin(BuildContext context, HouseUpdate u) async {
    try {
      await AppScope.read(context).updates.save(HouseUpdate(
            id: u.id,
            title: u.title,
            body: u.body,
            at: u.at,
            kind: u.kind,
            pinned: !u.pinned,
          ));
      showToast(u.title, title: u.pinned ? 'Unpinned' : 'Pinned to the top');
    } catch (e) {
      showToast('$e', title: 'Couldn’t change it', tone: ToastTone.error);
    }
  }

  Future<void> _remove(BuildContext context, HouseUpdate u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this update?'),
        content: Text('“${u.title}” will be taken off Home for everyone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.attention),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await AppScope.read(context).updates.remove(u);
      showToast(u.title, title: 'Update removed');
    } catch (e) {
      showToast('$e', title: 'Couldn’t remove it', tone: ToastTone.error);
    }
  }
}

// ------------------------------------------------------------------ Post

/// Post a new update, or edit one.
Future<void> openUpdateForm(BuildContext context, {HouseUpdate? update}) =>
    showAppSheet<void>(
      context,
      title: update == null ? 'Post an update' : 'Edit update',
      subtitle: update == null
          ? 'Shows on Home for everyone in the team.'
          : null,
      builder: (_) => _UpdateForm(update: update),
    );

class _UpdateForm extends StatefulWidget {
  const _UpdateForm({this.update});
  final HouseUpdate? update;

  @override
  State<_UpdateForm> createState() => _UpdateFormState();
}

class _UpdateFormState extends State<_UpdateForm> {
  late final _title = TextEditingController(text: widget.update?.title ?? '');
  late final _body = TextEditingController(text: widget.update?.body ?? '');
  late UpdateKind _kind = widget.update?.kind ?? UpdateKind.news;
  late bool _pinned = widget.update?.pinned ?? false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceWrap<UpdateKind>(
          options: [
            for (final k in UpdateKind.values) ChoiceOption(k, k.label, icon: k.icon)
          ],
          selected: {_kind},
          onChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('update-title'),
          label: 'Title',
          required: true,
          controller: _title,
          hint: 'e.g. Health camp on Saturday',
        ),
        const SizedBox(height: AppSpacing.md),
        AppTextField(
          key: const ValueKey('update-body'),
          label: 'What everyone should know',
          required: true,
          controller: _body,
          maxLines: 5,
          hint: 'When, where, what to do…',
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchRow(
          title: 'Pin to the top',
          subtitle: 'Stays first on Home until you unpin it',
          value: _pinned,
          onChanged: (v) => setState(() => _pinned = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncButton(
          key: const ValueKey('save-update'),
          label: widget.update == null ? 'Post' : 'Save',
          icon: Icons.campaign_outlined,
          onPressed: () async {
            if (_title.text.trim().length < 2 || _body.text.trim().isEmpty) {
              throw 'Add a title and a few words.';
            }
            final u = widget.update;
            await AppScope.read(context).updates.save(HouseUpdate(
                  id: u?.id ?? '',
                  title: _title.text,
                  body: _body.text,
                  at: u?.at ?? DateTime.now(),
                  kind: _kind,
                  pinned: _pinned,
                ));
            if (!context.mounted) return;
            Navigator.of(context).pop();
            showToast(_title.text.trim(),
                title: u == null ? 'Posted to Home' : 'Update saved');
          },
        ),
      ],
    );
  }
}
