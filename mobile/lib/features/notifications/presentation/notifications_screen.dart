import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_arch_header.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SfgDoorwayScaffold(
      headerHeight: 132,
      title: 'Notifications',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/dashboard');
        }
      },
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          if (state.isLoading && state.items.isEmpty) {
            return const SfgListStateView.loading(
              message: 'Loading notifications...',
            );
          }
          if (state.errorMessage != null && state.items.isEmpty) {
            return SfgListStateView.error(
              message: state.errorMessage!,
              onAction: () =>
                  context.read<NotificationsCubit>().loadNotifications(),
            );
          }
          if (state.items.isEmpty) {
            return const SfgListStateView.empty(
              icon: Icons.notifications_none_outlined,
              message: 'No notifications yet.',
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SfgStatusBanner(
                tone: SfgStatusTone.info,
                svgIcon: 'bell',
                message: 'Tap an unread notification to mark it as read.',
              ),
              const SizedBox(height: 16),
              for (final item in state.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: item.isRead ? AppColors.paper : AppColors.tintSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: item.isRead
                            ? AppColors.grey200
                            : AppColors.peach,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: item.isRead
                          ? null
                          : () => context.read<NotificationsCubit>().markAsRead(
                              item.id,
                            ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: item.isRead
                                    ? AppColors.grey100
                                    : AppColors.tint,
                              ),
                              alignment: Alignment.center,
                              child: SfgIcon(
                                item.isRead ? 'check-circle' : 'bell',
                                size: 20,
                                color: item.isRead
                                    ? AppColors.slate
                                    : AppColors.lintel,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 15,
                                      fontWeight: item.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.body,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      color: AppColors.slate,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.isRead ? 'Read' : 'Unread',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: item.isRead
                                          ? AppColors.slate
                                          : AppColors.lintel,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
