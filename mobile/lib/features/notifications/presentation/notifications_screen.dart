import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/feature_placeholder_view.dart';
import 'package:sfg_mobile/features/notifications/bloc/notifications_cubit.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: BlocBuilder<NotificationsCubit, NotificationsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state.errorMessage != null) {
            return Center(child: Text(state.errorMessage!));
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              const FeaturePlaceholderBanner(
                eyebrow: 'Local notifications placeholder',
                description: 'Tap an unread item to mark it read. Device notification channels plug in behind NotificationRepository next.',
                icon: Icons.notifications_active_outlined,
              ),
              const SizedBox(height: 18),
              for (final item in state.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    color: item.isRead ? AppColors.white : AppColors.orange50,
                    child: ListTile(
                      onTap: item.isRead
                          ? null
                          : () => context.read<NotificationsCubit>().markAsRead(
                              item.id,
                            ),
                      leading: CircleAvatar(
                        backgroundColor: item.isRead
                            ? AppColors.grey100
                            : AppColors.orange100,
                        child: Icon(
                          item.isRead
                              ? Icons.notifications_none
                              : Icons.notifications_active_outlined,
                          color: item.isRead
                              ? AppColors.grey500
                              : AppColors.orange800,
                        ),
                      ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          fontWeight: item.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                        ),
                      ),
                      subtitle: Text(item.body),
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
