import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_status_banner.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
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

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
              child: ListView(
                padding: EdgeInsets.all(tokens.spaceMd),
                children: [
                  const SfgStatusBanner(
                    tone: SfgStatusTone.info,
                    icon: Icons.notifications_active_outlined,
                    message: 'Tap an unread notification to mark it as read.',
                  ),
                  SizedBox(height: tokens.spaceMd),
                  for (final item in state.items)
                    Padding(
                      padding: EdgeInsets.only(bottom: tokens.spaceSm),
                      child: Card(
                        color: item.isRead
                            ? AppColors.white
                            : tokens.warningContainer,
                        child: ListTile(
                          onTap: item.isRead
                              ? null
                              : () => context
                                    .read<NotificationsCubit>()
                                    .markAsRead(item.id),
                          leading: CircleAvatar(
                            backgroundColor: item.isRead
                                ? tokens.disabledContainer
                                : AppColors.white,
                            child: Icon(
                              item.isRead
                                  ? Icons.mark_email_read_outlined
                                  : Icons.notifications_active_outlined,
                              color: item.isRead
                                  ? tokens.disabled
                                  : tokens.warning,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(
                                  fontWeight: item.isRead
                                      ? FontWeight.w500
                                      : FontWeight.w700,
                                ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.body),
                              SizedBox(height: tokens.spaceXs),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    item.isRead
                                        ? Icons.done_all
                                        : Icons.fiber_new_outlined,
                                    size: 14,
                                    color: item.isRead
                                        ? tokens.disabled
                                        : tokens.warning,
                                  ),
                                  SizedBox(width: tokens.spaceXs),
                                  Text(
                                    item.isRead ? 'Read' : 'Unread',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: item.isRead
                                              ? tokens.disabled
                                              : tokens.warning,
                                        ),
                                  ),
                                ],
                              ),
                            ],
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
}
