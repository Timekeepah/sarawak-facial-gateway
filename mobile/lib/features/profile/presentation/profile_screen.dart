import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/app/config/server_address_store.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_clipper.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:sfg_mobile/features/auth/bloc/auth_event.dart';
import 'package:sfg_mobile/features/auth/data/auth_repository.dart';
import 'package:sfg_mobile/features/profile/bloc/profile_cubit.dart';
import 'package:sfg_mobile/features/profile/data/media_picker_service.dart';
import 'package:sfg_mobile/features/profile/presentation/server_address_dialog.dart';

/// Screen 12 (Profile): flat `#EA580C` header 250 with arch photo frame (`84x98`)
/// and camera badge, overlapping white sheet with 56 dp action rows.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onVersionLongPress});

  final VoidCallback? onVersionLongPress;

  void _handleVersionLongPress(BuildContext context) {
    if (kReleaseMode) {
      return;
    }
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
          allowedOverrideHosts: config.parsedAllowedFaceHosts,
          allowOverride: !kReleaseMode,
        ),
      );
    } catch (_) {
      // No ServerAddressStore/AppConfig registered in this widget subtree.
    }
  }

  Future<void> _showAvatarSheet(BuildContext context) async {
    final source = await showModalBottomSheet<AvatarMediaSource>(
      context: context,
      barrierColor: const Color(0x99171717),
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('avatar_source_camera'),
              leading: const SfgIcon(
                'camera',
                size: 22,
                color: AppColors.lintel,
              ),
              title: const Text('Take a photo'),
              onTap: () =>
                  Navigator.of(sheetContext).pop(AvatarMediaSource.camera),
            ),
            ListTile(
              key: const Key('avatar_source_gallery'),
              leading: const SfgIcon(
                'image',
                size: 22,
                color: AppColors.lintel,
              ),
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
    final updated = await showDialog<String>(
      context: context,
      barrierColor: const Color(0x99171717),
      builder: (_) => _EditNameDialog(initialName: initialName),
    );
    if (updated != null && updated.isNotEmpty && context.mounted) {
      await context.read<ProfileCubit>().updateDisplayName(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    AccountState? accountState;
    try {
      accountState = context.watch<AuthBloc>().state.user?.accountState;
    } catch (_) {
      accountState = null;
    }

    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        final profile = state.profile;
        final statusText = accountState == AccountState.suspended
            ? AuthRepository.suspendedMessage
            : accountState == AccountState.active
            ? 'Active account'
            : null;

        return SfgDoorwayScaffold(
          headerHeight: 250,
          headerCenterWidget: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomRight,
            children: [
              Container(
                width: 84,
                height: 98,
                decoration: const BoxDecoration(
                  color: AppColors.tint,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(42)),
                ),
                child: ClipPath(
                  clipper: const SfgArchClipper(),
                  child: profile?.avatarBytes != null
                      ? Image.memory(
                          profile!.avatarBytes!,
                          width: 84,
                          height: 98,
                          fit: BoxFit.cover,
                        )
                      : (profile?.avatarUrl != null &&
                            profile!.avatarUrl!.isNotEmpty)
                      ? Image.network(
                          profile.avatarUrl!,
                          width: 84,
                          height: 98,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SfgArt(
                            'avatar-arch',
                            width: 84,
                            height: 98,
                            fit: BoxFit.cover,
                            semanticLabel: 'Profile picture placeholder',
                          ),
                        )
                      : const SfgArt(
                          'avatar-arch',
                          width: 84,
                          height: 98,
                          fit: BoxFit.cover,
                          semanticLabel: 'Profile picture placeholder',
                        ),
                ),
              ),
              Positioned(
                right: -12,
                bottom: -10,
                child: GestureDetector(
                  key: const Key('profile_avatar_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _showAvatarSheet(context),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.paper,
                        ),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: SfgIcon(
                              'camera',
                              size: 20,
                              color: AppColors.lintel,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: state.isLoading && profile == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.door),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (profile != null) ...[
                      Text(
                        profile.displayName,
                        key: const Key('profile_name_text'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 28,
                          height: 32 / 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                          color: AppColors.ink,
                        ),
                      ),
                      if (statusText != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          statusText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: accountState == AccountState.suspended
                                ? AppColors.red
                                : AppColors.green,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        profile.icNumberMasked,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: AppColors.slate,
                        ),
                      ),
                    ],
                    if (state.message != null) ...[
                      const SizedBox(height: 16),
                      SfgStatusBanner(
                        tone: SfgStatusTone.success,
                        message: state.message!,
                      ),
                    ],
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      SfgStatusBanner(
                        tone: SfgStatusTone.error,
                        message: state.errorMessage!,
                        trailing: state.cameraDenied
                            ? TextButton(
                                onPressed: () => context
                                    .read<ProfileCubit>()
                                    .openMediaSettings(),
                                child: const Text('Settings'),
                              )
                            : null,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _ProfileActionRow(
                      rowKey: const Key('profile_edit_name_button'),
                      svgIcon: 'pencil',
                      label: 'Edit name',
                      onTap: profile == null
                          ? null
                          : () => _showEditNameDialog(
                              context,
                              profile.displayName,
                            ),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      svgIcon: 'camera',
                      label: 'Change picture',
                      onTap: () => _showAvatarSheet(context),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      rowKey: const Key('profile_data_storage_tile'),
                      svgIcon: 'database',
                      label: 'Where my data lives',
                      onTap: () => context.push('/profile/data-storage'),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      rowKey: const Key('profile_change_pin_tile'),
                      svgIcon: 'pin-keypad',
                      label: 'Change PIN',
                      onTap: () => context.push('/profile/change-pin'),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      rowKey: const Key('profile_reenrol_face_tile'),
                      svgIcon: 'face-refresh',
                      label: 'Re-enrol face',
                      onTap: () => context.push('/profile/reenrol-face'),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      rowKey: const Key('profile_help_video_tile'),
                      svgIcon: 'play',
                      label: 'Help video',
                      onTap: () => context.push('/profile/help'),
                    ),
                    const Divider(color: AppColors.grey200),
                    _ProfileActionRow(
                      rowKey: const Key('profile_signout_button'),
                      svgIcon: 'sign-out',
                      label: 'Sign out',
                      isDestructive: true,
                      onTap: () => context.read<AuthBloc>().add(
                        const AuthSignOutRequested(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      key: const Key('profile_version_label'),
                      onLongPress: () => _handleVersionLongPress(context),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'SFG Mobile v1.0.0',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: AppColors.slate,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _ProfileActionRow extends StatelessWidget {
  const _ProfileActionRow({
    this.rowKey,
    required this.svgIcon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final Key? rowKey;
  final String svgIcon;
  final String label;
  final VoidCallback? onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final fgColor = isDestructive ? AppColors.red : AppColors.ink;
    final iconColor = isDestructive ? AppColors.red : AppColors.lintel;
    final iconBg = isDestructive ? AppColors.redSoft : AppColors.tint;

    return InkWell(
      key: rowKey,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconBg,
                ),
                alignment: Alignment.center,
                child: SfgIcon(svgIcon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ),
              if (!isDestructive)
                const SfgIcon(
                  'chevron-right',
                  size: 20,
                  color: AppColors.slate,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit name'),
      content: TextField(
        key: const Key('edit_name_field'),
        controller: _controller,
        decoration: const InputDecoration(labelText: 'Full name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('edit_name_save_button'),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 52)),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
