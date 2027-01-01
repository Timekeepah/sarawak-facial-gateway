import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:video_player/video_player.dart';

/// Abstraction over `video_player` so F8 tests run without platform codecs.
abstract class HelpVideoController extends ChangeNotifier {
  bool get isInitialized;
  bool get isPlaying;
  Duration get position;
  Duration get duration;
  double get aspectRatio;

  Future<void> initialize();
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration target);
  Widget buildVideoView();
}

class AssetHelpVideoController extends HelpVideoController {
  AssetHelpVideoController({required String assetPath})
    : _controller = VideoPlayerController.asset(assetPath) {
    _controller.addListener(notifyListeners);
  }

  final VideoPlayerController _controller;

  @override
  bool get isInitialized => _controller.value.isInitialized;

  @override
  bool get isPlaying => _controller.value.isPlaying;

  @override
  Duration get position => _controller.value.position;

  @override
  Duration get duration => _controller.value.duration;

  @override
  double get aspectRatio => _controller.value.aspectRatio > 0
      ? _controller.value.aspectRatio
      : (16 / 9);

  @override
  Future<void> initialize() => _controller.initialize();

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> seekTo(Duration target) => _controller.seekTo(target);

  @override
  Widget buildVideoView() => VideoPlayer(_controller);

  @override
  void dispose() {
    _controller.removeListener(notifyListeners);
    unawaited(_controller.dispose());
    super.dispose();
  }
}

class HelpVideoScreen extends StatefulWidget {
  const HelpVideoScreen({super.key, this.controllerFactory});

  static const String defaultAssetPath = 'assets/videos/sfg_help_guide.mp4';
  final HelpVideoController Function()? controllerFactory;

  @override
  State<HelpVideoScreen> createState() => _HelpVideoScreenState();
}

class _HelpVideoScreenState extends State<HelpVideoScreen> {
  late final HelpVideoController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller =
        widget.controllerFactory?.call() ??
        AssetHelpVideoController(assetPath: HelpVideoScreen.defaultAssetPath);
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      await _controller.initialize();
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load the help video.');
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _format(Duration value) {
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Help video')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tokens.maxContentWidth),
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final totalMs = _controller.duration.inMilliseconds;
              final posMs = _controller.position.inMilliseconds.clamp(
                0,
                totalMs > 0 ? totalMs : 0,
              );
              final progress = totalMs > 0 ? posMs / totalMs : 0.0;

              return ListView(
                padding: EdgeInsets.all(tokens.spaceXl),
                children: [
                  Text(
                    'Quick walkthrough',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  SizedBox(height: tokens.spaceXs),
                  Text(
                    'Learn how to enrol your face, protect payments with your '
                    'PIN, browse kiosks, and view receipts offline.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  SizedBox(height: tokens.spaceLg),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(tokens.radiusLg),
                    child: AspectRatio(
                      aspectRatio: _controller.isInitialized
                          ? _controller.aspectRatio
                          : 16 / 9,
                      child: _error != null
                          ? ColoredBox(
                              color: AppColors.grey100,
                              child: Center(child: Text(_error!)),
                            )
                          : _controller.isInitialized
                          ? _controller.buildVideoView()
                          : const ColoredBox(
                              color: AppColors.ink,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                    ),
                  ),
                  SizedBox(height: tokens.spaceMd),
                  LinearProgressIndicator(
                    key: const Key('help_video_progress'),
                    value: progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(tokens.radiusPill),
                    color: AppColors.orange600,
                    backgroundColor: AppColors.grey200,
                  ),
                  SizedBox(height: tokens.spaceSm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_format(_controller.position)),
                      Text(_format(_controller.duration)),
                    ],
                  ),
                  SizedBox(height: tokens.spaceLg),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('help_video_play_pause_button'),
                          onPressed: !_controller.isInitialized
                              ? null
                              : () {
                                  if (_controller.isPlaying) {
                                    unawaited(_controller.pause());
                                  } else {
                                    unawaited(_controller.play());
                                  }
                                },
                          icon: Icon(
                            _controller.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          label: Text(_controller.isPlaying ? 'Pause' : 'Play'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
