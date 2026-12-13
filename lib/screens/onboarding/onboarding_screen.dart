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
  static const Duration _videoDuration = Duration(seconds: 8);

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
      } else if (currentIndex == 1) {
        _secondFrameController.stop();
      }
      setState(() {
        currentIndex++;
      });
      if (currentIndex == 1) _prepareSecondFrames();
    }
  }

  Widget _centerLayout(Widget? currentChild, List<Widget> previousChildren) {
    return Stack(
      alignment: Alignment.center,
      children: [...previousChildren, if (currentChild != null) currentChild],
    );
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

        final landscape = constraints.maxWidth > constraints.maxHeight;
        final sheetMaxHeight =
            constraints.maxHeight *
            (landscape
                ? 0.78
                : constraints.maxHeight < 620
                ? 0.62
                : 0.46);
        return Stack(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 750),
              switchInCurve: Curves.easeOutExpo,
              switchOutCurve: Curves.easeInExpo,
              layoutBuilder: _centerLayout,
              transitionBuilder: (child, animation) {
                final curved = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutExpo,
                );

                return FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
                    child: child,
                  ),
                );
              },
              child: SizedBox(
                key: ValueKey(item.image),
                height: double.infinity,
                width: double.infinity,
                child: Image.asset(item.image, fit: BoxFit.cover),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 650),
                switchInCurve: Curves.easeOutExpo,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: _centerLayout,
                transitionBuilder: (child, animation) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutExpo,
                  );

                  return FadeTransition(
                    opacity: curved,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.96,
                        end: 1.0,
                      ).animate(curved),
                      child: child,
                    ),
                  );
                },
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: sheetMaxHeight),
                  child: Container(
                    key: ValueKey(item.title),
                    width: double.infinity,
                    padding: EdgeInsets.fromLTRB(
                      constraints.maxWidth < 360 ? 16 : 22,
                      constraints.maxHeight < 620 ? 20 : 32,
                      constraints.maxWidth < 360 ? 16 : 22,
                      20,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(36),
                        topRight: Radius.circular(36),
                      ),
                    ),
                    child: SingleChildScrollView(
                      physics: const ClampingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: darkGreen,
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF333333),
                              fontSize: 15.5,
                              height: 1.45,
                            ),
                          ),
                          SizedBox(
                            height: constraints.maxHeight < 620 ? 16 : 24,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: List.generate(
                                  items.length,
                                  (index) => AnimatedContainer(
                                    duration: const Duration(milliseconds: 350),
                                    curve: Curves.easeOutCubic,
                                    margin: const EdgeInsets.only(right: 8),
                                    width: currentIndex == index ? 30 : 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: currentIndex == index
                                          ? darkGreen
                                          : const Color(0xFFE0E0E0),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                  ),
                                ),
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                height: 52,
                                width: currentIndex == items.length - 1
                                    ? 145
                                    : 112,
                                child: ElevatedButton(
                                  onPressed: () => _next(items),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: darkGreen,
                                    foregroundColor: Colors.white,
                                    elevation: 12,
                                    shadowColor: darkGreen.withValues(
                                      alpha: 0.35,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 250),
                                    layoutBuilder: _centerLayout,
                                    child: currentIndex == items.length - 1
                                        ? Text(
                                            lang.t("getStarted"),
                                            key: const ValueKey("start"),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w900,
                                            ),
                                          )
                                        : Row(
                                            key: const ValueKey("next"),
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  lang.t("next"),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              const Icon(
                                                Icons.arrow_forward_rounded,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(
          key: ValueKey(currentIndex),
          child: currentIndex <= 1 ? content : SafeArea(child: content),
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
