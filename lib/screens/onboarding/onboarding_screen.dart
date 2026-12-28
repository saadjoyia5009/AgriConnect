import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/language_provider.dart';
import '../auth/login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  static const Color darkGreen = Color(0xFF0E5A3C);
  static const int _frameCount = 192;
  static const int _thirdFrameCount = 120;
  static const Duration _videoDuration = Duration(seconds: 8);
  static const Duration _thirdVideoDuration = Duration(seconds: 5);

  int currentIndex = 0;
  late final AnimationController _frameController;
  int _frameIndex = 0;
  bool _framesReady = false;
  bool _didPrepareFrames = false;
  int _frameCacheWidth = 720;
  late final AnimationController _secondFrameController;
  int _secondFrameIndex = 0;
  bool _secondFramesReady = false;
  bool _didPrepareSecondFrames = false;
  late final AnimationController _thirdFrameController;
  int _thirdFrameIndex = 0;
  bool _thirdFramesReady = false;
  bool _didPrepareThirdFrames = false;

  @override
  void initState() {
    super.initState();
    _frameController = AnimationController(
      vsync: this,
      duration: _videoDuration,
    )..addListener(_advanceFrame);
    _secondFrameController = AnimationController(
      vsync: this,
      duration: _videoDuration,
    )..addListener(_advanceSecondFrame);
    _thirdFrameController = AnimationController(
      vsync: this,
      duration: _thirdVideoDuration,
    )..addListener(_advanceThirdFrame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didPrepareFrames) {
      _didPrepareFrames = true;
      _frameCacheWidth =
          (MediaQuery.sizeOf(context).width *
                  MediaQuery.devicePixelRatioOf(context))
              .round()
              .clamp(1, 720);
      _prepareFrames();
    }
  }

  @override
  void dispose() {
    _frameController
      ..removeListener(_advanceFrame)
      ..dispose();
    _secondFrameController
      ..removeListener(_advanceSecondFrame)
      ..dispose();
    _thirdFrameController
      ..removeListener(_advanceThirdFrame)
      ..dispose();
    _evictFrameWindow();
    _evictSecondFrameWindow();
    _evictThirdFrameWindow();
    super.dispose();
  }

  String _framePath(int index) =>
      'assets/images/onboarding_video/frame_${(index + 1).toString().padLeft(4, '0')}.jpg';

  ImageProvider _frameProvider(int index) =>
      ResizeImage(AssetImage(_framePath(index)), width: _frameCacheWidth);

  String _secondFramePath(int index) =>
      'assets/images/onboarding_video2/frame_${(index + 1).toString().padLeft(4, '0')}.jpg';

  ImageProvider _secondFrameProvider(int index) =>
      ResizeImage(AssetImage(_secondFramePath(index)), width: _frameCacheWidth);

  String _thirdFramePath(int index) =>
      'assets/images/onboarding_video3/frame_${(index + 1).toString().padLeft(6, '0')}.jpg';

  ImageProvider _thirdFrameProvider(int index) =>
      ResizeImage(AssetImage(_thirdFramePath(index)), width: _frameCacheWidth);

  Future<void> _prepareFrames() async {
    await _precacheFrameWindow(0);
    if (!mounted) return;

    setState(() => _framesReady = true);
    _frameController.repeat();
  }

  Future<void> _precacheFrameWindow(int startIndex) async {
    for (var offset = 0; offset < 4; offset++) {
      await precacheImage(
        _frameProvider((startIndex + offset) % _frameCount),
        context,
      );
    }
  }

  void _advanceFrame() {
    if (!mounted || currentIndex != 0) return;

    final nextIndex =
        (_frameController.value * _frameCount).floor() % _frameCount;
    if (nextIndex == _frameIndex) return;

    setState(() => _frameIndex = nextIndex);
    _precacheFrameWindow((nextIndex + 1) % _frameCount);

    // Keep only a small rolling cache; 192 decoded 720x1280 frames would use
    // hundreds of megabytes on a mobile device.
    _frameProvider((nextIndex - 6 + _frameCount) % _frameCount).evict();
  }

  Future<void> _prepareSecondFrames() async {
    if (_didPrepareSecondFrames) return;
    _didPrepareSecondFrames = true;

    for (var offset = 0; offset < 4; offset++) {
      await precacheImage(_secondFrameProvider(offset), context);
    }
    if (!mounted || currentIndex != 1) return;

    setState(() => _secondFramesReady = true);
    _secondFrameController.repeat();
  }

  void _advanceSecondFrame() {
    if (!mounted || currentIndex != 1) return;

    final nextIndex =
        (_secondFrameController.value * _frameCount).floor() % _frameCount;
    if (nextIndex == _secondFrameIndex) return;

    setState(() => _secondFrameIndex = nextIndex);
    for (var offset = 1; offset <= 4; offset++) {
      precacheImage(
        _secondFrameProvider((nextIndex + offset) % _frameCount),
        context,
      );
    }
    _secondFrameProvider((nextIndex - 6 + _frameCount) % _frameCount).evict();
  }

  Future<void> _prepareThirdFrames() async {
    if (_didPrepareThirdFrames) return;
    _didPrepareThirdFrames = true;

    for (var offset = 0; offset < 4; offset++) {
      await precacheImage(_thirdFrameProvider(offset), context);
    }
    if (!mounted || currentIndex != 2) return;

    setState(() => _thirdFramesReady = true);
    _thirdFrameController.repeat();
  }

  void _advanceThirdFrame() {
    if (!mounted || currentIndex != 2) return;

    final nextIndex =
        (_thirdFrameController.value * _thirdFrameCount).floor() %
        _thirdFrameCount;
    if (nextIndex == _thirdFrameIndex) return;

    setState(() => _thirdFrameIndex = nextIndex);
    // Precache only the next leading-edge frame entering the 4-frame buffer.
    precacheImage(
      _thirdFrameProvider((nextIndex + 4) % _thirdFrameCount),
      context,
    );
    _thirdFrameProvider(
      (nextIndex - 6 + _thirdFrameCount) % _thirdFrameCount,
    ).evict();
  }

  void _evictFrameWindow() {
    for (var offset = -6; offset <= 4; offset++) {
      final idx = (_frameIndex + offset + _frameCount) % _frameCount;
      _frameProvider(idx).evict();
    }
  }

  void _evictSecondFrameWindow() {
    for (var offset = -6; offset <= 4; offset++) {
      final idx = (_secondFrameIndex + offset + _frameCount) % _frameCount;
      _secondFrameProvider(idx).evict();
    }
  }

  void _evictThirdFrameWindow() {
    for (var offset = -6; offset <= 4; offset++) {
      final idx = (_thirdFrameIndex + offset + _thirdFrameCount) %
          _thirdFrameCount;
      _thirdFrameProvider(idx).evict();
    }
  }

  List<_OnboardingItem> _items(LanguageProvider lang) {
    return [
      _OnboardingItem(
        image: 'assets/images/onboarding.jpeg',
        title: 'Smart Farming Starts Here',
        subtitle: 'Empowering farmers with digital agricultural solutions.',
      ),
      _OnboardingItem(
        image: 'assets/images/onboarding2.jpeg',
        title: 'Buy & Sell Smarter',
        subtitle:
            'Connect directly with buyers and explore agricultural products.',
      ),
      _OnboardingItem(
        image: 'assets/images/img.png',
        title: lang.t('onboardingDirectMarketplaceTitle'),
        subtitle: lang.t('onboardingDirectMarketplaceSubtitle'),
      ),
    ];
  }

  void _next(List<_OnboardingItem> items) {
    if (currentIndex == items.length - 1) {
      _thirdFrameController.stop();
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 550),
          pageBuilder: (_, animation, __) => const LoginScreen(),
          transitionsBuilder: (_, animation, __, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );

            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
                child: child,
              ),
            );
          },
        ),
      );
    } else {
      if (currentIndex == 0) {
        _frameController.stop();
        _evictFrameWindow();
      } else if (currentIndex == 1) {
        _secondFrameController.stop();
        _evictSecondFrameWindow();
      }
      setState(() {
        currentIndex++;
      });
      if (currentIndex == 1) {
        _prepareSecondFrames();
      } else if (currentIndex == 2) {
        _prepareThirdFrames();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final items = _items(lang);
    final item = items[currentIndex];

    final content = LayoutBuilder(
      builder: (context, constraints) {
        if (currentIndex == 0) {
          return _buildVideoFirstPage(context, constraints, item, items);
        }
        if (currentIndex == 1) {
          return _buildVideoSecondPage(context, constraints, item, items);
        }
        return _buildVideoThirdPage(context, constraints, item, items, lang);
      },
    );

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(
          key: ValueKey(currentIndex),
          child: content,
        ),
      ),
    );
  }

  Widget _buildVideoFirstPage(
    BuildContext context,
    BoxConstraints constraints,
    _OnboardingItem item,
    List<_OnboardingItem> items,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_framesReady)
          Image(
            image: _frameProvider(_frameIndex),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          )
        else
          Image.asset('assets/images/onboarding.jpeg', fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33000000), Color(0x05000000), Color(0xB8000000)],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(flex: 5),
                Text(
                  item.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    color: Color(0xFFF6F6F6),
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: List.generate(
                        items.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 8),
                          width: index == 0 ? 30 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: index == 0
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 52,
                      width: 124,
                      child: ElevatedButton(
                        onPressed: () => _next(items),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: darkGreen,
                          elevation: 10,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Next',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoSecondPage(
    BuildContext context,
    BoxConstraints constraints,
    _OnboardingItem item,
    List<_OnboardingItem> items,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_secondFramesReady)
          Image(
            image: _secondFrameProvider(_secondFrameIndex),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          )
        else
          Image.asset('assets/images/onboarding2.jpeg', fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33000000), Color(0x05000000), Color(0xB8000000)],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(flex: 5),
                Text(
                  item.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    color: Color(0xFFF6F6F6),
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: List.generate(
                        items.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 8),
                          width: index == 1 ? 30 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: index == 1
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 52,
                      width: 124,
                      child: ElevatedButton(
                        onPressed: () => _next(items),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: darkGreen,
                          elevation: 10,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Next',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoThirdPage(
    BuildContext context,
    BoxConstraints constraints,
    _OnboardingItem item,
    List<_OnboardingItem> items,
    LanguageProvider lang,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image(
          image: _thirdFrameProvider(_thirdFramesReady ? _thirdFrameIndex : 0),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x33000000), Color(0x05000000), Color(0xB8000000)],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(flex: 5),
                Text(
                  item.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    color: Color(0xFFF6F6F6),
                    fontSize: 16,
                    height: 1.45,
                    fontWeight: FontWeight.w500,
                    shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
                  ),
                ),
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: List.generate(
                        items.length,
                        (index) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 8),
                          width: index == 2 ? 30 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: index == 2
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 52,
                      width: 148,
                      child: ElevatedButton(
                        onPressed: () => _next(items),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: darkGreen,
                          elevation: 10,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        child: Text(
                          lang.t('getStarted'),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _OnboardingItem {
  final String image;
  final String title;
  final String subtitle;

  const _OnboardingItem({
    required this.image,
    required this.title,
    required this.subtitle,
  });
}
