import 'dart:math' as math;
import 'package:flutter/material.dart';

class SplashScreen extends StatefulWidget {
  /// splash শেষ হলে কী হবে, এখানে আপনার নেভিগেশন বসান
  final void Function(BuildContext context) onDone;

  /// ঐচ্ছিক: অ্যাপ চালুর কাজ (গান লোড, পারমিশন, ডাটাবেস ইত্যাদি)।
  /// দেওয়া থাকলে splash অন্তত ৩.২ সেকেন্ড চলবে, কাজ বাকি থাকলে তা শেষ হওয়া পর্যন্ত অপেক্ষা করবে।
  final Future<void> Function()? init;

  const SplashScreen({super.key, required this.onDone, this.init});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _intro;
  late final AnimationController _glow;
  late final AnimationController _time;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _nameFade;
  late final Animation<Offset> _nameSlide;
  late final Animation<double> _tagFade;

  static const _purple = Color(0xFFB86BFF);
  static const _violet = Color(0xFF7C3AED);

  @override
  void initState() {
    super.initState();

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _logoScale = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.0, 0.45, curve: Curves.elasticOut),
      ),
    );
    _logoFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.0, 0.20, curve: Curves.easeOut),
    );

    _nameFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.40, 0.70, curve: Curves.easeIn),
    );
    _nameSlide = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _intro,
        curve: const Interval(0.40, 0.70, curve: Curves.easeOutCubic),
      ),
    );
    _tagFade = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0.65, 0.90, curve: Curves.easeIn),
    );

    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    // বারের নাচের ঘড়ি: ১ ঘণ্টার লুপ, যাতে সাইন ঢেউ কখনো ঝাঁকুনি না খায়
    _time = AnimationController(
      vsync: this,
      duration: const Duration(hours: 1),
    )..repeat();

    _run();
  }

  Future<void> _run() async {
    _intro.forward();
    try {
      await Future.wait([
        Future.delayed(const Duration(milliseconds: 3200)),
        if (widget.init != null) widget.init!(),
      ]);
    } catch (_) {
      // init ব্যর্থ হলেও splash আটকে থাকবে না
    }
    if (!mounted) return;
    widget.onDone(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final name in const [
      'logo_m',
      'bar_big_left',
      'bar_big_right',
      'bar_small_left',
      'bar_small_right',
    ]) {
      precacheImage(AssetImage('assets/images/$name.png'), context);
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    _glow.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SizedBox.expand(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _glow,
                        builder: (_, __) {
                          final v = Curves.easeInOut.transform(_glow.value);
                          return Container(
                            width: 240 + 50 * v,
                            height: 240 + 50 * v,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  _violet.withOpacity(0.18 + 0.22 * v),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: EqualizerLogo(width: 250, time: _time),
                        ),
                      ),
                    ],
                  ),
                ),
                SlideTransition(
                  position: _nameSlide,
                  child: FadeTransition(
                    opacity: _nameFade,
                    child: ShaderMask(
                      shaderCallback: (rect) => const LinearGradient(
                        colors: [Colors.white, Color(0xFFD9B8FF)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ).createShader(rect),
                      child: Image.asset(
                        'assets/images/wordmark.png',
                        width: 240,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FadeTransition(
                  opacity: _tagFade,
                  child: const Text(
                    'Feel Every Beat',
                    style: TextStyle(
                      fontSize: 14,
                      letterSpacing: 3,
                      color: _purple,
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              bottom: 60,
              child: AnimatedBuilder(
                animation: _intro,
                builder: (_, __) => SizedBox(
                  width: 120,
                  height: 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: _intro.value,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation(_violet),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// M লোগো, দুই পাশে চারটা নরমভাবে নাচা বার।
/// অবস্থান ও মাপ আসল লোগো ছবির পিক্সেল থেকে নেওয়া (১০৬৪ × ৬২৭ ক্যানভাস)।
class EqualizerLogo extends StatelessWidget {
  final double width;
  final Animation<double> time; // ১ ঘণ্টার লুপ (০..১)

  const EqualizerLogo({super.key, required this.width, required this.time});

  static const _canvasW = 1064.0;
  static const _canvasH = 627.0;

  // নাচ বদলাতে চাইলে এই দুটো সংখ্যা বদলান
  static const _amp = 0.25; // বার কতটা ওঠানামা করবে (০.২৫ = ±২৫%)
  static const _speed = 0.75; // নাচের গতি (বাড়ালে দ্রুত)

  // (ফাইল, left, top, w, h, ফ্রিকোয়েন্সি, ফেজ)
  static const _bars = [
    _BarSpec('bar_small_left', 0, 241, 110, 205, 1.00, 0.0),
    _BarSpec('bar_big_left', 117, 151, 127, 373, 0.80, 1.9),
    _BarSpec('bar_big_right', 822, 150, 126, 374, 0.90, 3.6),
    _BarSpec('bar_small_right', 954, 241, 110, 206, 1.10, 5.1),
  ];

  @override
  Widget build(BuildContext context) {
    final k = width / _canvasW;

    return SizedBox(
      width: width,
      height: _canvasH * k,
      child: AnimatedBuilder(
        animation: time,
        builder: (_, __) {
          final t = time.value * 3600.0; // সেকেন্ডে সময়
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 252 * k,
                top: 0,
                width: 560 * k,
                height: 627 * k,
                child: Image.asset('assets/images/logo_m.png'),
              ),
              for (final b in _bars)
                Positioned(
                  left: b.left * k,
                  top: b.top * k,
                  width: b.w * k,
                  height: b.h * k,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(1.0, _scaleY(b, t), 1.0),
                    child: Image.asset('assets/images/${b.file}.png'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  double _scaleY(_BarSpec b, double t) {
    // শুরুর ০.৯ সেকেন্ডে নাচের জোর ধীরে ধীরে বাড়ে
    final r = (t / 0.9).clamp(0.0, 1.0);
    final ramp = r * r * (3 - 2 * r);

    final w = 2 * math.pi * b.freq * _speed;
    final v = 0.75 * math.sin(w * t + b.phase) +
        0.25 * math.sin(w * 1.7 * t + b.phase * 2);

    return 1.0 + _amp * ramp * v;
  }
}

class _BarSpec {
  final String file;
  final double left, top, w, h, freq, phase;
  const _BarSpec(
      this.file, this.left, this.top, this.w, this.h, this.freq, this.phase);
}