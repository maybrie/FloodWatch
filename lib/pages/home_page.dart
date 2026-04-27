import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../auth_service.dart';
import '../services/admin_alert_service.dart';
import '../services/safety_utility_service.dart';
import 'app_palette.dart';
import 'report_models.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    this.refreshToken = 0,
  });

  final int refreshToken;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const List<String> _notifyAlarmAssetPaths = <String>[
    'audio/Red Alert.mp3',
  ];

  bool _loading = true;
  int _preparedCount = 0;
  final int _totalItems = EmergencyChecklistService.defaultItems.length;
  ReporterStats _stats = const ReporterStats(
    totalReports: 0,
    distinctDays: 0,
    streakDays: 0,
    redAlerts: 0,
  );
  List<ReporterBadge> _badges = const <ReporterBadge>[];
  List<AdminAlert> _authorityAlerts = const <AdminAlert>[];
  StreamSubscription<AdminAlert>? _authorityAlertSubscription;
  final AudioPlayer _notifyAudioPlayer = AudioPlayer();
  OverlayEntry? _floatingAlertEntry;
  Timer? _floatingAlertTimer;
  bool _audioPrimed = false;

  @override
  void initState() {
    super.initState();
    _authorityAlerts = AdminAlertService.visibleAlerts.value;
    AdminAlertService.visibleAlerts.addListener(_syncAuthorityAlerts);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _authorityAlerts.isEmpty) {
        return;
      }
      _showFloatingAuthorityAlert(_authorityAlerts.first, isLiveNotify: false);
    });
    _authorityAlertSubscription = AdminAlertService.publishedAlerts.listen((AdminAlert alert) {
      if (!mounted) {
        return;
      }
      _showFloatingAuthorityAlert(alert, isLiveNotify: true);
      _playNotifyAlarm();
    });
    _loadDashboardData();
  }

  @override
  void dispose() {
    AdminAlertService.visibleAlerts.removeListener(_syncAuthorityAlerts);
    _authorityAlertSubscription?.cancel();
    _floatingAlertTimer?.cancel();
    _floatingAlertEntry?.remove();
    _notifyAudioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playNotifyAlarm() async {
    for (final String assetPath in _notifyAlarmAssetPaths) {
      try {
        await _notifyAudioPlayer.stop();
        await _notifyAudioPlayer.play(AssetSource(assetPath));
        return;
      } catch (_) {
        // Try the next asset path.
      }
    }
  }

  Future<void> _primeNotifyAudio() async {
    if (_audioPrimed) {
      return;
    }

    _audioPrimed = true;
    for (final String assetPath in _notifyAlarmAssetPaths) {
      try {
        await _notifyAudioPlayer.stop();
        await _notifyAudioPlayer.setVolume(0);
        await _notifyAudioPlayer.play(AssetSource(assetPath));
        await _notifyAudioPlayer.stop();
        await _notifyAudioPlayer.setVolume(1);
        return;
      } catch (_) {
        // Try the next asset path, or allow another pointer event to retry.
      }
    }

    _audioPrimed = false;
  }

  void _showFloatingAuthorityAlert(
    AdminAlert alert, {
    required bool isLiveNotify,
  }) {
    final String prefix = isLiveNotify ? 'Authority alert' : 'Latest authority alert';
    final String detail = alert.detail.trim();
    if (!mounted) {
      return;
    }

    _floatingAlertTimer?.cancel();
    _floatingAlertEntry?.remove();

    final OverlayState? overlayState = Overlay.of(context, rootOverlay: true);
    if (overlayState == null) {
      return;
    }

    _floatingAlertEntry = OverlayEntry(
      builder: (BuildContext overlayContext) {
        return Positioned.fill(
          child: IgnorePointer(
            ignoring: true,
            child: Material(
              color: Colors.black.withValues(alpha: 0.22),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(16),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    color: AppPalette.navyCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 22,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF6B6B),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              prefix,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        alert.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (detail.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          detail,
                          style: TextStyle(
                            color: AppPalette.slate.withValues(alpha: 0.95),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    overlayState.insert(_floatingAlertEntry!);
    _floatingAlertTimer = Timer(const Duration(seconds: 4), () {
      _floatingAlertEntry?.remove();
      _floatingAlertEntry = null;
      _floatingAlertTimer = null;
    });
  }

  void _syncAuthorityAlerts() {
    if (!mounted) {
      return;
    }
    setState(() {
      _authorityAlerts = AdminAlertService.visibleAlerts.value;
    });
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _loadDashboardData();
    }
  }

  Future<void> _loadDashboardData() async {
    final String? username = await AuthService().getCurrentSession();
    if (username == null || username.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
      });
      return;
    }

    final Map<String, bool> checklist = await EmergencyChecklistService.loadState(username);
    final ReporterStats stats = await ReportRepository.statsForUser(username);
    final List<ReporterBadge> badges = BadgeEngine.badgesForStats(stats);

    if (!mounted) {
      return;
    }
    setState(() {
      _preparedCount = EmergencyChecklistService.countDone(checklist);
      _stats = stats;
      _badges = badges;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _primeNotifyAudio(),
      child: Scaffold(
        backgroundColor: AppPalette.navy,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppPalette.teal.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.dashboard_customize_outlined, color: AppPalette.teal),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'FloodWatch Dashboard',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Quick status overview, readiness tracker, and reporting access.',
                  style: TextStyle(
                    color: AppPalette.slate.withValues(alpha: 0.9),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 18),
                _HighlightCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'Go Bag Readiness',
                  value: _loading ? 'Loading...' : '$_preparedCount / $_totalItems items ready',
                  subtitle: 'Track this in the Safety page checklist',
                ),
                const SizedBox(height: 14),
                _HighlightCard(
                  icon: Icons.analytics_outlined,
                  title: 'Report History',
                  value: _loading ? 'Loading...' : '${_stats.totalReports} total submissions',
                  subtitle: _loading
                      ? 'Loading your recent reports...'
                      : 'View your latest flood reports at a glance',
                ),
                const SizedBox(height: 14),
                _AuthorityAlertsCard(alerts: _authorityAlerts),
                const SizedBox(height: 14),
                const _WeatherWidgetCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthorityAlertsCard extends StatelessWidget {
  const _AuthorityAlertsCard({required this.alerts});

  final List<AdminAlert> alerts;

  String _formatTimestamp(DateTime timestamp) {
    final DateTime local = timestamp.toLocal();
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final int normalizedHour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String minute = local.minute.toString().padLeft(2, '0');
    final String period = local.hour >= 12 ? 'PM' : 'AM';
    final String date = '${months[local.month - 1]} ${local.day}, ${local.year}';
    return '$date at $normalizedHour:$minute $period';
  }

  String _formatAgo(DateTime timestamp) {
    final Duration diff = DateTime.now().toLocal().difference(timestamp.toLocal());
    if (diff.isNegative || diff.inSeconds < 60) {
      return 'just now';
    }
    if (diff.inMinutes < 60) {
      final int minutes = diff.inMinutes;
      return minutes == 1 ? '1 min ago' : '$minutes mins ago';
    }
    if (diff.inHours < 24) {
      final int hours = diff.inHours;
      return hours == 1 ? '1 hr ago' : '$hours hrs ago';
    }
    if (diff.inDays < 7) {
      final int days = diff.inDays;
      return days == 1 ? '1 day ago' : '$days days ago';
    }

    final int weeks = (diff.inDays / 7).floor();
    return weeks == 1 ? '1 wk ago' : '$weeks wks ago';
  }

  Color _severityColor(String severity) {
    final String normalized = severity.toLowerCase();
    if (normalized.contains('critical')) {
      return const Color(0xFFFF7B7B);
    }
    if (normalized.contains('high')) {
      return const Color(0xFFFDC44C);
    }
    if (normalized.contains('moderate')) {
      return const Color(0xFF7AC8FF);
    }
    return const Color(0xFF63D18A);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppPalette.navySoft, AppPalette.navyCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.campaign_outlined, color: Color(0xFFFF7B7B), size: 20),
              ),
              const SizedBox(width: 10),
              const Text(
                'Authority Flood Alerts',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            alerts.isEmpty
                ? 'No active authority warning yet. Updates appear here in real time.'
                : 'Latest published warnings from admin control center.',
            style: TextStyle(
              color: AppPalette.slate.withValues(alpha: 0.92),
              fontSize: 12,
            ),
          ),
          if (alerts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ...alerts.take(3).map((AdminAlert alert) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E2136),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 0.5),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: _severityColor(alert.severity),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            alert.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            alert.detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.ibmPlexMono(
                              color: AppPalette.slate.withValues(alpha: 0.95),
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Notified: ${_formatTimestamp(alert.notifiedAt ?? alert.timestamp)}',
                            style: GoogleFonts.ibmPlexMono(
                              color: AppPalette.slate.withValues(alpha: 0.82),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatAgo(alert.timestamp),
                      style: GoogleFonts.ibmPlexMono(
                        color: AppPalette.slate.withValues(alpha: 0.82),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard({
    required this.icon,
    required this.title,
    required this.value,
    this.subtitle = '',
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppPalette.navySoft, AppPalette.navyCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.teal.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppPalette.teal.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppPalette.teal, size: 20),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.95),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: AppPalette.slate.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherWidgetCard extends StatelessWidget {
  const _WeatherWidgetCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppPalette.navySoft, AppPalette.navyCard],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppPalette.teal.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppPalette.teal.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.cloudy_snowing, color: AppPalette.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '28°C • Heavy Rain',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Rainfall status: Continuous showers',
                  style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.95)),
                ),
                const SizedBox(height: 2),
                Text(
                  'Batangas City — Updated just now',
                  style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.82), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
