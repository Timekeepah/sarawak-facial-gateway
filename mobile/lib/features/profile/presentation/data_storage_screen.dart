import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';

/// Transparency screen explaining where each piece of user data is stored.
class DataStorageScreen extends StatelessWidget {
  const DataStorageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Data and storage')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
          child: ListView(
            padding: EdgeInsets.all(tokens.spaceXl),
            children: [
              Text(
                'Where my data lives',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              SizedBox(height: tokens.spaceSm),
              Text(
                'SFG keeps only what is needed to run the wallet prototype and '
                'never stores raw face enrolment pictures.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              SizedBox(height: tokens.spaceLg),
              const _StorageCard(
                icon: Icons.vpn_key_outlined,
                title: 'Login session',
                location: 'On this phone (Android secure storage)',
                detail:
                    'Encrypted auth token stored via Android Keystore so you '
                    'stay signed in safely. Removed immediately on sign-out.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.person_outline,
                title: 'Minimal offline profile',
                location: 'On this phone (SQLite: sfg_receipts.db)',
                detail:
                    'Stores only your user ID, display name, masked IC, and '
                    'account state so offline sign-in works safely. Full IC '
                    'numbers and emails are never cached offline.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.notifications_outlined,
                title: 'Saved payment and top-up alerts',
                location: 'On this phone (SQLite: sfg_receipts.db)',
                detail:
                    'Per-user history of completed kiosk payments and top-ups '
                    'for this account. Cleared on sign-out.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.offline_pin_outlined,
                title: 'Receipts and kiosks cache',
                location: 'On this phone (SQLite: sfg_receipts.db)',
                detail:
                    'Saved per signed-in user so receipts and kiosk details '
                    'remain readable offline. User receipts are cleared on '
                    'sign-out.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.photo_outlined,
                title: 'Profile picture',
                location: 'Supabase Storage (private bucket: avatars)',
                detail:
                    'Resized to 512 px JPEG under avatars/<your-id>/avatar.jpg '
                    'with a local offline copy on this phone that is cleared '
                    'on sign-out.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.face_outlined,
                title: 'Face scan photos',
                location: 'Temporary capture only — deleted right away',
                detail:
                    'The camera briefly writes a temporary image file that the '
                    'app deletes immediately after reading it into memory. '
                    'Frames are checked in memory on the face service without '
                    'keeping a permanent camera picture; only encrypted '
                    'numeric templates are stored.',
              ),
              SizedBox(height: tokens.spaceMd),
              const _StorageCard(
                icon: Icons.lock_outline,
                title: 'Debug-only server address override',
                location: 'Debug builds only (Android secure storage)',
                detail:
                    'Accepted only for allowlisted https:// hosts in debug '
                    'builds and disabled completely in release builds.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StorageCard extends StatelessWidget {
  const _StorageCard({
    required this.icon,
    required this.title,
    required this.location,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String location;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Card(
      child: Padding(
        padding: EdgeInsets.all(tokens.spaceLg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.orange800),
            SizedBox(width: tokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  SizedBox(height: tokens.spaceXs),
                  Text(
                    location,
                    style: const TextStyle(
                      color: AppColors.orange800,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  SizedBox(height: tokens.spaceXs),
                  Text(detail, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
