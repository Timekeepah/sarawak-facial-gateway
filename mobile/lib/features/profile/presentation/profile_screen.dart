import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/presentation/server_address_dialog.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onVersionLongPress});

  final VoidCallback? onVersionLongPress;

  void _handleVersionLongPress(BuildContext context) {
    final overrideCallback = onVersionLongPress;
    if (overrideCallback != null) {
      overrideCallback();
      return;
    }
    try {
      final store = context.read<ServerAddressStore>();
      final config = context.read<AppConfig>();
      unawaited(
        showServerAddressDialog(
          context,
          store: store,
          defaultBaseUrl: config.faceApiBaseUrl,
        ),
      );
    } catch (_) {
      // No ServerAddressStore/AppConfig registered in this widget subtree.
    }
  }

  Future<void> _showAvatarSheet(BuildContext context) async {
    final source = await showModalBottomSheet<AvatarMediaSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('avatar_source_camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () =>
                  Navigator.of(sheetContext).pop(AvatarMediaSource.camera),
            ),
            ListTile(
              key: const Key('avatar_source_gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () =>
                  Navigator.of(sheetContext).pop(AvatarMediaSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source != null && context.mounted) {
      await context.read<ProfileCubit>().pickAndUploadAvatar(source);
    }
  }

  Future<void> _showEditNameDialog(
    BuildContext context,
    String initialName,
  ) async {
    final controller = TextEditingController(text: initialName);
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(
          key: const Key('edit_name_field'),
          controller: controller,
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('edit_name_save_button'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated != null && updated.isNotEmpty && context.mounted) {
      await context.read<ProfileCubit>().updateDisplayName(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: BlocBuilder<ProfileCubit, ProfileState>(
        builder: (context, state) {
          if (state.isLoading && state.profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final profile = state.profile;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceXl,
                  tokens.spaceSm,
                  tokens.spaceXl,
                  tokens.spaceXxl,
                ),
                children: [
                  if (profile != null)
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(tokens.spaceXl),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                InkWell(
                                  key: const Key('profile_avatar_button'),
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _showAvatarSheet(context),
                                  child: CircleAvatar(
                                    radius: 30,
                                    backgroundColor: AppColors.orange100,
                                    backgroundImage: profile.avatarBytes != null
                                        ? MemoryImage(profile.avatarBytes!)
                                        : null,
                                    child: profile.avatarBytes == null
                                        ? Text(
                                            _initials(profile.displayName),
                                            style: const TextStyle(
                                              color: AppColors.orange900,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 18,
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                                SizedBox(width: tokens.spaceMd),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profile.displayName,
                                        key: const Key('profile_name_text'),
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                      SizedBox(height: tokens.spaceXs),
                                      Text(
                                        profile.icNumberMasked,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  key: const Key('profile_edit_name_button'),
                                  tooltip: 'Edit name',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _showEditNameDialog(
                                    context,
                                    profile.displayName,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: tokens.spaceMd),
                            OutlinedButton.icon(
                              onPressed: () => _showAvatarSheet(context),
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Update profile picture'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (state.message != null) ...[
                    SizedBox(height: tokens.spaceMd),
                    Text(
                      state.message!,
                      style: TextStyle(
                        color: tokens.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    SizedBox(height: tokens.spaceMd),
                    Container(
                      padding: EdgeInsets.all(tokens.spaceMd),
                      decoration: BoxDecoration(
                        color: tokens.errorContainer,
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: TextStyle(
                                color: tokens.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (state.cameraDenied)
                            TextButton(
                              onPressed: () => context
                                  .read<ProfileCubit>()
                                  .openMediaSettings(),
                              child: const Text('Settings'),
                            ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: tokens.spaceLg),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          key: const Key('profile_data_storage_tile'),
                          leading: const Icon(Icons.storage_outlined),
                          title: const Text('Data and storage'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/profile/data-storage'),
                        ),
                        const Divider(),
                        ListTile(
                          key: const Key('profile_change_pin_tile'),
                          leading: const Icon(Icons.pin_outlined),
                          title: const Text('Change PIN'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/profile/change-pin'),
                        ),
                        const Divider(),
                        ListTile(
                          key: const Key('profile_reenrol_face_tile'),
                          leading: const Icon(Icons.face_retouching_natural),
                          title: const Text('Re-enrol face'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/profile/reenrol-face'),
                        ),
                        const Divider(),
                        ListTile(
                          key: const Key('profile_help_video_tile'),
                          leading: const Icon(Icons.play_circle_outline),
                          title: const Text('Help video'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/profile/help'),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: tokens.spaceLg),
                  FilledButton.icon(
                    key: const Key('profile_signout_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ink,
                    ),
                    onPressed: () => context.read<AuthBloc>().add(
                      const AuthSignOutRequested(),
                    ),
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
                  ),
                  SizedBox(height: tokens.spaceXl),
                  GestureDetector(
                    key: const Key('profile_version_label'),
                    onLongPress: () => _handleVersionLongPress(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'SFG Mobile v1.0.0',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.grey500,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return parts.isEmpty ? 'SF' : parts;
  }
}
