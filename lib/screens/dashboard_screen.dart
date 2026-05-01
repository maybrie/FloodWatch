import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../auth_service.dart';
import '../constants/colors.dart';
import '../services/admin_alert_service.dart';
import '../pages/report_models.dart';
import '../widgets/alert_item.dart';
import '../widgets/stat_card.dart';

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('✓ $message', style: const TextStyle()),
      duration: const Duration(milliseconds: 2200),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: grayBg,
    ),
  );
}

String formatReadableDateTime(DateTime dateTime) {
  final DateTime local = dateTime.toLocal();
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final int normalizedHour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final String minute = local.minute.toString().padLeft(2, '0');
  final String period = local.hour >= 12 ? 'PM' : 'AM';
  final String date = '${months[local.month - 1]} ${local.day}, ${local.year}';
  final String time = '$normalizedHour:$minute $period';
  return 'Date: $date  Time: $time';
}
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with TickerProviderStateMixin {
  final AuthService _authService = AuthService();
  late final AnimationController _livePulseController;
  late final Animation<double> _livePulseOpacity;
  Timer? _clockTimer;
  Timer? _reportRefreshTimer;
  final ValueNotifier<String> _clockText = ValueNotifier<String>('');
  bool _reportsLoading = true;
  List<ReportEntry> _reports = <ReportEntry>[];

  @override
  void initState() {
    super.initState();
    _livePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _livePulseOpacity = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _livePulseController, curve: Curves.easeInOut),
    );

    _initializeDashboard();
  }

  Future<void> _initializeDashboard() async {
    final bool authorized = await _authService.isCurrentSessionAdmin();
    if (!mounted) {
      return;
    }

    if (!authorized) {
      await _authService.clearSession();
      if (!mounted) {
        return;
      }
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/admin/login',
        (Route<dynamic> route) => false,
      );
      return;
    }

    _clockText.value = _formatTime(DateTime.now());
    _loadReports();
    _reportRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadReports();
    });
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (!mounted) {
        return;
      }
      _clockText.value = _formatTime(DateTime.now());
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _reportRefreshTimer?.cancel();
    _livePulseController.dispose();
    _clockText.dispose();
    super.dispose();
  }

  String _formatTime(DateTime now) {
    final String hour = (now.hour % 12 == 0 ? 12 : now.hour % 12)
        .toString()
        .padLeft(2, '0');
    final String minute = now.minute.toString().padLeft(2, '0');
    final String second = now.second.toString().padLeft(2, '0');
    final String period = now.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute:$second $period';
  }

  String _cleanAlertDetail(String detail) {
    final String cleaned = detail
        .replaceAll(RegExp(r'\s*(?:·\s*)?Notified Date:\s*.*$'), '')
        .replaceAll(RegExp(r'\s*(?:·\s*)?Updated\s*.*$'), '')
        .trim();
    return cleaned;
  }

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

  Future<void> _handleAlertAction(AdminAlert alert, String action) async {
    if (action == 'update') {
      await AdminAlertService.updateAlert(
        id: alert.id,
        title: alert.title,
        detail: '${alert.detail}\nUpdated ${_formatTime(DateTime.now())}',
        severity: alert.severity,
      );
      return;
    }

    if (action == 'resolve') {
      await AdminAlertService.resolveAlert(alert.id);
      return;
    }

    if (action == 'notify') {
      await AdminAlertService.notifyAlert(
        id: alert.id,
        title: '${alert.severity} warning: ${alert.title}',
        detail: alert.detail,
      );
    }
  }

  Future<void> _showCreateAlertDialog() async {
    await _showAlertDialog(
      dialogTitle: 'Create Authority Alert',
      submitLabel: 'Publish',
      initialTitle: '',
      initialDetail: '',
      initialSeverity: 'CRITICAL',
      onSubmit: (String title, String detail, String severity) async {
        await AdminAlertService.publishAlert(
          title: title,
          detail: detail,
          severity: severity,
        );
      },
      successMessage: 'Alert created',
    );
  }

  Future<void> _showEditAlertDialog(AdminAlert alert) async {
    await _showAlertDialog(
      dialogTitle: 'Edit Active Alert',
      submitLabel: 'Update',
      initialTitle: alert.title,
      initialDetail: _cleanAlertDetail(alert.detail),
      initialSeverity: alert.severity,
      onSubmit: (String title, String detail, String severity) async {
        await AdminAlertService.updateAlert(
          id: alert.id,
          title: title,
          detail: detail,
          severity: severity,
        );
      },
      successMessage: 'Alert updated',
    );
  }

  Future<void> _showAlertDialog({
    required String dialogTitle,
    required String submitLabel,
    required String initialTitle,
    required String initialDetail,
    required String initialSeverity,
    required Future<void> Function(String title, String detail, String severity) onSubmit,
    required String successMessage,
  }) async {
    final TextEditingController titleController = TextEditingController();
    final TextEditingController detailController = TextEditingController();
    String selectedSeverity = initialSeverity;

    titleController.text = initialTitle;
    detailController.text = initialDetail;

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder:
              (
                BuildContext context,
                void Function(void Function()) setDialogState,
              ) {
                return AlertDialog(
                  backgroundColor: grayBg,
                  title: Text(
                    dialogTitle,
                    style: const TextStyle(color: textPrimary),
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        TextField(
                          controller: titleController,
                          style: const TextStyle(color: textPrimary),
                          decoration: const InputDecoration(
                            labelText: 'Title',
                            labelStyle: TextStyle(color: textSecondary),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: detailController,
                          maxLines: 3,
                          style: const TextStyle(color: textPrimary),
                          decoration: const InputDecoration(
                            labelText: 'Details',
                            labelStyle: TextStyle(color: textSecondary),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          value: selectedSeverity,
                          dropdownColor: grayBg,
                          style: const TextStyle(color: textPrimary),
                          decoration: const InputDecoration(
                            labelText: 'Severity',
                            labelStyle: TextStyle(color: textSecondary),
                          ),
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem<String>(
                              value: 'CRITICAL',
                              child: Text('CRITICAL'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'HIGH',
                              child: Text('HIGH'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'MODERATE',
                              child: Text('MODERATE'),
                            ),
                            DropdownMenuItem<String>(
                              value: 'LOW',
                              child: Text('LOW'),
                            ),
                          ],
                          onChanged: (String? value) {
                            if (value == null) {
                              return;
                            }
                            setDialogState(() {
                              selectedSeverity = value;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: textSecondary),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final String title = titleController.text.trim();
                        final String detail = detailController.text.trim();
                        if (title.isEmpty || detail.isEmpty) {
                          return;
                        }

                        await onSubmit(title, detail, selectedSeverity);

                        if (!mounted) {
                          return;
                        }

                        Navigator.of(dialogContext).pop();
                        showToast(context, successMessage);
                      },
                      child: Text(
                        submitLabel,
                        style: const TextStyle(color: blue),
                      ),
                    ),
                  ],
                );
              },
        );
      },
    );

    titleController.dispose();
    detailController.dispose();
  }

  Future<void> _showManageUsersSheet() async {
    final AuthService authService = AuthService();
    List<AppUserDetailRecord> users = await authService.listUserDetails();

    if (!mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: grayBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Manage Users',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close, color: textPrimary),
                    ),
                  ],
                ),
                Text(
                  '${users.length} registered account${users.length == 1 ? '' : 's'}',
                  style: const TextStyle(color: textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: users.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No users yet.',
                              style: TextStyle(color: textSecondary),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: users.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            final AppUserDetailRecord user = users[index];

                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: blueBg.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      _UserAvatarThumb(avatarBase64: user.avatarBase64),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              user.fullName.isEmpty ? user.username : user.fullName,
                                              style: const TextStyle(
                                                color: textPrimary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '@${user.username}',
                                              style: const TextStyle(
                                                color: textSecondary,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _ContactRow(
                                    icon: Icons.phone,
                                    label: 'Phone',
                                    value: user.phone,
                                  ),
                                  const SizedBox(height: 6),
                                  _ContactRow(
                                    icon: Icons.location_on_outlined,
                                    label: 'Address',
                                    value: user.address,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _loadReports() async {
    final List<ReportEntry> all = await ReportRepository.loadAll();
    final Map<String, ReportEntry> deduped = <String, ReportEntry>{};
    for (final ReportEntry report in all) {
      deduped[report.id] = report;
    }
    final List<ReportEntry> reports = deduped.values.toList()
      ..sort(
        (ReportEntry a, ReportEntry b) => b.createdAt.compareTo(a.createdAt),
      );

    if (!mounted) {
      return;
    }

    setState(() {
      _reports = reports;
      _reportsLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              _buildTopBar(context),
              const SizedBox(height: 10),
              _buildSummaryCards(),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: _buildActiveAlertsPanel()),
                    const SizedBox(width: 10),
                    Expanded(child: _buildQuickActionsPanel()),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _buildRecentReportsPanel(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: grayBg,
        border: Border(
          bottom: BorderSide(
            width: 0.5,
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.water_drop,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'FloodWatch Admin',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    'Batangas Region · Dashboard',
                    style: const TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: redBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: <Widget>[
                FadeTransition(
                  opacity: _livePulseOpacity,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: red,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'LIVE',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: redText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ValueListenableBuilder<String>(
            valueListenable: _clockText,
            builder: (BuildContext context, String value, Widget? child) {
              return Text(
                value,
                style: const TextStyle(
                  fontSize: 11,
                  color: grayText,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () async {
              await AuthService().clearSession();
              if (!context.mounted) {
                return;
              }
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (Route<dynamic> route) => false,
              );
            },
            icon: const Icon(Icons.logout, size: 18, color: textPrimary),
            tooltip: 'Logout',
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    return ValueListenableBuilder<AdminAlertStats>(
      valueListenable: AdminAlertService.stats,
      builder:
          (BuildContext context, AdminAlertStats alertStats, Widget? child) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: StatCard(
                      label: 'REPORTS TODAY',
                      value: _reportsLoading
                          ? '...'
                          : _reports.length.toString(),
                      valueColor: textPrimary,
                      delta: 'Live user submissions',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatCard(
                      label: 'ACTIVE ALERTS',
                      value: alertStats.activeAlerts.toString(),
                      valueColor: red,
                      delta: 'Shared with user page',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatCard(
                      label: 'RESOLVED',
                      value: alertStats.resolvedAlerts.toString(),
                      valueColor: green,
                      delta: 'Marked as resolved',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StatCard(
                      label: 'HIGH-RISK AREAS',
                      value: alertStats.highRiskAreas.toString(),
                      valueColor: amber,
                      delta: 'Critical/High active',
                    ),
                  ),
                ],
              ),
            );
          },
    );
  }

  Widget _buildActiveAlertsPanel() {
    return ValueListenableBuilder<List<AdminAlert>>(
      valueListenable: AdminAlertService.alerts,
      builder: (BuildContext context, List<AdminAlert> alerts, Widget? child) {
        return Container(
          decoration: BoxDecoration(
            color: grayBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              width: 0.5,
              color: Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: Row(
                  children: <Widget>[
                    const Text(
                      'ACTIVE ALERTS',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: redBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${alerts.length} active',
                        style: const TextStyle(
                          fontSize: 10,
                          color: redText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _showCreateAlertDialog,
                      tooltip: 'Add alert update',
                      icon: const Icon(
                        Icons.add_circle_outline,
                        color: blueText,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              if (alerts.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Text(
                    'No active alerts yet.',
                    style: TextStyle(color: textSecondary, fontSize: 12),
                  ),
                )
              else
                ...alerts.map((AdminAlert alert) {
                  final int index = alerts.indexOf(alert);
                  final String alertMeta = <String>[
                    alert.detail.trim(),
                    'Updated: ${_formatTimestamp(alert.notifiedAt ?? alert.timestamp)}',
                  ].where((String item) => item.isNotEmpty).join('\n');
                  return AlertItem(
                    severity: alert.severity,
                    location: alert.title,
                    meta: alertMeta,
                    badgeBg: _severityBgFor(alert.severity),
                    badgeText: _severityColorFor(alert.severity),
                    showDivider: index < alerts.length - 1,
                    onTap: () => showToast(context, alert.title),
                    actions: <AlertAction>[
                      AlertAction(
                        label: 'EDIT',
                        color: blue,
                        icon: Icons.edit_outlined,
                        onPressed: () async {
                          await _showEditAlertDialog(alert);
                          if (!mounted) {
                            return;
                          }
                          showToast(context, 'Edit saved');
                        },
                      ),
                    
                      AlertAction(
                        label: 'RESOLVE',
                        color: green,
                        onPressed: () async {
                          await _handleAlertAction(alert, 'resolve');
                          if (!mounted) {
                            return;
                          }
                          showToast(context, 'Resolve successful');
                        },
                      ),
                      AlertAction(
                        label: 'NOTIFY',
                        color: red,
                        onPressed: () async {
                          await _handleAlertAction(alert, 'notify');
                          if (!mounted) {
                            return;
                          }
                          showToast(context, 'Notify successful');
                        },
                      ),
                    ], 
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuickActionsPanel() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: grayBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          width: 0.5,
          color: Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'QUICK ACTIONS',
              style: TextStyle(
                color: textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _QuickActionTile(
              bgColor: redBg,
              iconBg: red,
              icon: Icons.warning_amber,
              title: 'Create New Alert',
              subtitle: 'Publish immediately',
              onTap: () async {
                await AdminAlertService.publishAlert(
                  title: 'Authority update: New flood warning issued',
                  detail:
                      'A fresh warning was published for Batangas low-lying zones.',
                  severity: 'CRITICAL',
                );
                if (!mounted) {
                  return;
                }
                showToast(context, 'Create New Alert');
              },
            ),
            const SizedBox(height: 6),
            _QuickActionTile(
              bgColor: blueBg,
              iconBg: blue,
              icon: Icons.assignment,
              title: 'View All Reports',
              subtitle: 'Live user submissions',
              onTap: () => _showAllReports(context),
            ),
            const SizedBox(height: 6),
            _QuickActionTile(
              bgColor: tealBg,
              iconBg: teal,
              icon: Icons.people,
              title: 'Manage Users',
              subtitle: 'Registered accounts',
              onTap: _showManageUsersSheet,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentReportsPanel() {
    final List<ReportEntry> visibleReports = _reports.take(6).toList();

    return Container(
      decoration: BoxDecoration(
        color: grayBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          width: 0.5,
          color: Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Text(
                  'RECENT REPORTS',
                  style: TextStyle(
                    color: textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: blueBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _reportsLoading ? 'Loading...' : '${_reports.length} total',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: blueText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_reportsLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(strokeWidth: 2, color: blue),
                ),
              )
            else if (visibleReports.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No reports submitted yet.',
                  style: TextStyle(color: textSecondary.withValues(alpha: 0.9)),
                ),
              )
            else
              ...visibleReports.asMap().entries.map((
                MapEntry<int, ReportEntry> entry,
              ) {
                final bool isLast = entry.key == visibleReports.length - 1;
                return _AdminReportTile(
                  report: entry.value,
                  showDivider: !isLast,
                  onTap: () => _showReportDetails(entry.value),
                );
              }),
          ],
        ),
      ),
    );
  }

  Future<void> _showAllReports(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: grayBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (BuildContext sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (BuildContext context, ScrollController scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(16),
              children: _reports
                  .map(
                    (ReportEntry report) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AdminReportTile(
                        report: report,
                        showDivider: false,
                        onTap: () => _showReportDetails(report),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        );
      },
    );
  }

  Future<void> _showReportDetails(ReportEntry report) async {
    final Uint8List? bytes = _decodeReportImage(report.imageBase64);

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: grayBg,
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          report.name,
                          style: const TextStyle(
                            color: textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close, color: textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _detailRow('Reporter', report.username),
                  _detailRow('Address', report.address),
                  _detailRow(
                    'Flood level',
                    FloodLevels.byValue(report.level).label,
                  ),
                  _detailRow(
                    'Submitted',
                    formatReadableDateTime(report.createdAt),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Attached image',
                    style: TextStyle(
                      color: textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (bytes != null && bytes.isNotEmpty)
                    GestureDetector(
                      onTap: () => _showImageDialog(report.imageBase64!),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          bytes,
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _imageFallback(),
                        ),
                      ),
                    )
                  else
                    _imageFallback(),
                  const SizedBox(height: 8),
                  const Text(
                    'Tap the image to view it larger.',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showImageDialog(String encodedImage) async {
    final Uint8List? bytes = _decodeReportImage(encodedImage);
    if (bytes == null || bytes.isEmpty) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 3,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        );
      },
    );
  }

  Uint8List? _decodeReportImage(String? encodedImage) {
    if (encodedImage == null || encodedImage.trim().isEmpty) {
      return null;
    }
    try {
      return base64Decode(encodedImage);
    } catch (_) {
      return null;
    }
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: textSecondary, fontSize: 12),
          children: <InlineSpan>[
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                color: textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
      ),
    );
  }

  Widget _imageFallback() {
    return Container(
      width: double.infinity,
      height: 180,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: blueBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'No image attached',
        style: TextStyle(color: textPrimary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.bgColor,
    required this.iconBg,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color bgColor;
  final Color iconBg;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: textSecondary, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertData {
  const _AlertData({
    required this.severity,
    required this.location,
    required this.meta,
    required this.severityColor,
    required this.severityBg,
    required this.detail,
  });

  final String severity;
  final String location;
  final String meta;
  final Color severityColor;
  final Color severityBg;
  final String detail;

  factory _AlertData.fromAdminAlert(AdminAlert alert) {
    return _AlertData(
      severity: alert.severity,
      location: alert.title,
      meta: alert.detail,
      severityColor: _severityColorFor(alert.severity),
      severityBg: _severityBgFor(alert.severity),
      detail: alert.detail,
    );
  }
}

Color _severityColorFor(String severity) {
  final String normalized = severity.toLowerCase();
  if (normalized.contains('critical')) {
    return redText;
  }
  if (normalized.contains('high')) {
    return amberText;
  }
  if (normalized.contains('moderate')) {
    return blueText;
  }
  return greenText;
}

Color _severityBgFor(String severity) {
  final String normalized = severity.toLowerCase();
  if (normalized.contains('critical')) {
    return redBg;
  }
  if (normalized.contains('high')) {
    return amberBg;
  }
  if (normalized.contains('moderate')) {
    return blueBg;
  }
  return greenBg;
}

class _ReportData {
  const _ReportData({
    required this.location,
    required this.status,
    required this.description,
    required this.timestamp,
    required this.statusBg,
    required this.statusText,
  });

  final String location;
  final String status;
  final String description;
  final String timestamp;
  final Color statusBg;
  final Color statusText;
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final String text = value.trim().isEmpty ? '—' : value.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 14, color: textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(color: textSecondary, fontSize: 11),
              children: <InlineSpan>[
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    color: textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _UserAvatarThumb extends StatelessWidget {
  const _UserAvatarThumb({required this.avatarBase64});

  final String? avatarBase64;

  @override
  Widget build(BuildContext context) {
    final String? raw = avatarBase64?.trim();
    final Uint8List? bytes = (raw == null || raw.isEmpty)
        ? null
        : (() {
            try {
              return base64Decode(raw);
            } catch (_) {
              return null;
            }
          })();

    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: blueBg,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: ClipOval(
        child: bytes == null
            ? const Icon(Icons.person, color: textSecondary, size: 22)
            : Image.memory(bytes, fit: BoxFit.cover),
      ),
    );
  }
}

class _AdminReportTile extends StatelessWidget {
  const _AdminReportTile({
    required this.report,
    required this.showDivider,
    required this.onTap,
  });

  final ReportEntry report;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final FloodLevelOption level = FloodLevels.byValue(report.level);

    final Color statusBg = level.value == FloodLevels.red.value
        ? redBg
        : level.value == FloodLevels.yellow.value
        ? amberBg
        : blueBg;
    final Color statusText = level.value == FloodLevels.red.value
        ? redText
        : level.value == FloodLevels.yellow.value
        ? amberText
        : blueText;
    final Uint8List? imageBytes = _decodeBase64(report.imageBase64);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(
                  bottom: BorderSide(
                    color: Colors.black.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                )
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    report.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    level.label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: statusText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              report.address,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: textSecondary),
            ),
            const SizedBox(height: 6),
            Text(
              'Reporter: ${report.username}',
              style: const TextStyle(fontSize: 10, color: textSecondary),
            ),
            if (imageBytes != null && imageBytes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(
                  imageBytes,
                  width: double.infinity,
                  height: 120,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    color: blueBg,
                    alignment: Alignment.center,
                    child: const Text(
                      'Image unavailable',
                      style: TextStyle(color: textPrimary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap to open full details',
                style: TextStyle(fontSize: 10, color: textSecondary),
              ),
            ],
            const SizedBox(height: 4),
           Text(
                'Submitted: Date: ${formatReadableDateTime(report.createdAt).split(' ').take(3).join(' ')}  Time: ${formatReadableDateTime(report.createdAt).split(' ').skip(3).join(' ')}',
                style: const TextStyle(fontSize: 10, color: textSecondary),
              ),
          ],
        ),
      ),
    );
  }

  Uint8List? _decodeBase64(String? encodedImage) {
    if (encodedImage == null || encodedImage.trim().isEmpty) {
      return null;
    }
    try {
      return base64Decode(encodedImage);
    } catch (_) {
      return null;
    }
  }
}
