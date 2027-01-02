import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sfg_mobile/features/profile/data/supabase_profile_repository.dart';

import 'fixtures.dart';

class Paths extends PathProviderPlatform {
  final Directory dir;
  Paths(this.dir);
  @override
  Future<String?> getApplicationSupportPath() async => dir.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    '5 logout during avatar download leaves no file after cleanup',
    () async {
      final tmp = await dir();
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = Paths(tmp);
      addTearDown(() {
        PathProviderPlatform.instance = previous;
      });
      final started = Completer<void>(), resume = Completer<void>();
      final c = client((r) async {
        if (r.url.path.endsWith('profiles')) {
          return ok(r, {
            'id': 'A',
            'full_name': 'Fixture',
            'avatar_path': 'A/avatar.jpg',
          });
        }
        if (r.url.path.contains('/sign/')) return ok(r, {'signedURL': '/test'});
        if (r.url.path.contains('avatar.jpg')) {
          started.complete();
          await resume.future;
          return http.Response.bytes([1, 2, 3], 200, request: r);
        }
        return ok(r, {});
      });
      await c.auth.setInitialSession(session('A'));
      final repo = SupabaseProfileRepository(client: c);
      final get = repo.getProfile(userId: 'A');
      await started.future.timeout(const Duration(seconds: 4));
      await c.auth.signOut();
      await repo.clearLocalDataForUser('A');
      await c.auth.setInitialSession(session('B'));
      resume.complete();
      await get;
      expect(tmp.listSync(recursive: true).whereType<File>().length, 0);
    },
  );
}
