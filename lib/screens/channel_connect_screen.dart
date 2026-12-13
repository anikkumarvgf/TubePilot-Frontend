import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_decor.dart';
import '../widgets/app_popups.dart';
import '../widgets/common.dart';
import 'dashboard_screen.dart';

class ChannelConnectScreen extends StatefulWidget {
  final bool isFirstTime;
  const ChannelConnectScreen({super.key, required this.isFirstTime});

  @override
  State<ChannelConnectScreen> createState() => _ChannelConnectScreenState();
}

class _ChannelConnectScreenState extends State<ChannelConnectScreen> {
  bool _busy = false;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkExistingChannel());
  }

  Future<void> _checkExistingChannel() async {
    try {
      final result = await ApiService.instance.getYoutubeChannel();
      final channel = result['channel'];
      if (result['success'] == true && channel is Map && mounted) {
        await _complete(channel);
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final accessToken = await context.read<AuthProvider>().authorizeYoutubeChannel();
      await ApiService.instance.connectYoutube(accessToken);
      final result = await ApiService.instance.getYoutubeChannel();
      final channel = result['channel'];
      if (result['success'] != true || channel is! Map) {
        throw Exception('YouTube connection could not be verified. Please try again.');
      }
      if (mounted) await _complete(channel);
    } catch (error) {
      if (mounted) showApiError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(Map channel) async {
    final title = (channel['channelTitle'] ?? 'Your YouTube channel').toString();
    final preferences = await SharedPreferences.getInstance();
    final showTutorial = widget.isFirstTime && preferences.getBool('hasSeenWelcomeSlide') != true;
    if (showTutorial) {
      await preferences.setBool('hasSeenWelcomeSlide', true);
      if (!mounted) return;
      await showWelcomePopup(context, channelTitle: title);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const _WelcomeSlideTutorial()));
      return;
    }
    if (mounted) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const DashboardScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Connect Your YouTube Channel')),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(gradient: AppColors.gradient, shape: BoxShape.circle),
                    child: const Icon(Icons.smart_display_rounded, color: Colors.white, size: 44),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Connect Your YouTube Channel',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: UiColors.purpleDark),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'TubePilot requests permission to see your channel and upload videos only when you approve.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.surfaces.textDim, height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _busy || _checking ? null : _connect,
                      icon: _busy || _checking
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.link_rounded),
                      label: Text(_checking ? 'Checking channel...' : 'Connect YouTube Channel'),
                      style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeSlideTutorial extends StatefulWidget {
  const _WelcomeSlideTutorial();

  @override
  State<_WelcomeSlideTutorial> createState() => _WelcomeSlideTutorialState();
}

class _WelcomeSlideTutorialState extends State<_WelcomeSlideTutorial> {
  static const _slides = <(IconData, String, String)>[
    (Icons.cloud_upload_rounded, 'Upload Video', 'Choose a video and prepare it for publishing.'),
    (Icons.schedule_rounded, 'Schedule at Best Time', 'Pick a time and let TubePilot handle the schedule.'),
    (Icons.auto_awesome_rounded, 'Grow with AI Tools', 'Create titles, descriptions and SEO suggestions.'),
  ];

  final PageController _controller = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted) return;
      if (_index == _slides.length - 1) {
        _timer?.cancel();
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const DashboardScreen()));
        return;
      }
      _index++;
      _controller.animateToPage(_index, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(automaticallyImplyLeading: false, title: const Text('Welcome to TubePilot')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _slides.length,
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(gradient: AppColors.gradient, borderRadius: BorderRadius.circular(26)),
                            child: Icon(slide.$1, size: 52, color: Colors.white),
                          ),
                          const SizedBox(height: 28),
                          Text(slide.$2, textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: UiColors.purpleDark)),
                          const SizedBox(height: 10),
                          Text(slide.$3, textAlign: TextAlign.center,
                              style: TextStyle(color: context.surfaces.textDim, height: 1.4)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 28),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_slides.length, (index) => Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: index == _index ? UiColors.plum : UiColors.plum.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                  )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}