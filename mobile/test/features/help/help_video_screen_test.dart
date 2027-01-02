import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_theme.dart';
import 'package:sfg_mobile/features/help/presentation/help_video_screen.dart';

class _FakeHelpVideoController extends HelpVideoController {
  bool _initialized = false;
  bool _playing = false;
  Duration _position = Duration.zero;
  final Duration _duration = const Duration(seconds: 35);

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isPlaying => _playing;

  @override
  Duration get position => _position;

  @override
  Duration get duration => _duration;

  @override
  double get aspectRatio => 16 / 9;

  @override
  Future<void> initialize() async {
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {
    _playing = true;
    _position = const Duration(seconds: 10);
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration target) async {
    _position = target;
    notifyListeners();
  }

  @override
  Widget buildVideoView() => const ColoredBox(
    key: Key('fake_help_video_surface'),
    color: AppColors.orange600,
  );
}

void main() {
  testWidgets('F8: Help video shows progress bar and toggles play and pause', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = _FakeHelpVideoController();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: HelpVideoScreen(controllerFactory: () => controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fake_help_video_surface')), findsOneWidget);
    expect(find.byKey(const Key('help_video_progress')), findsOneWidget);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('00:35'), findsOneWidget);

    await tester.tap(find.byKey(const Key('help_video_play_pause_button')));
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('00:10'), findsOneWidget);

    await tester.tap(find.byKey(const Key('help_video_play_pause_button')));
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);
  });
}
