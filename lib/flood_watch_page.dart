import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

class FloodReport {
  const FloodReport({
    required this.name,
    required this.address,
    required this.level,
    required this.createdAt,
  });

  final String name;
  final String address;
  final String level;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'address': address,
    'level': level,
    'createdAt': createdAt.toIso8601String(),
  };

  static FloodReport fromJson(Map<String, dynamic> json) {
    return FloodReport(
      name: (json['name'] ?? '') as String,
      address: (json['address'] ?? '') as String,
      level: (json['level'] ?? '') as String,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '') as String) ??
          DateTime.now(),
    );
  }
}

class FloodWatchPage extends StatefulWidget {
  const FloodWatchPage({
    super.key,
    this.enableEmbeddedVideos = true,
  });

  final bool enableEmbeddedVideos;

  @override
  State<FloodWatchPage> createState() => _FloodWatchPageState();
}

class _FloodWatchPageState extends State<FloodWatchPage> {
  static const String _reportsKey = 'floodReports';

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _infoKey = GlobalKey();
  final GlobalKey _reportKey = GlobalKey();
  final GlobalKey _contactsKey = GlobalKey();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  final List<FloodReport> _reports = <FloodReport>[];
  String? _selectedLevel;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _scrollToSection(GlobalKey key) async {
    final BuildContext? sectionContext = key.currentContext;
    if (sectionContext == null) {
      return;
    }

    await Scrollable.ensureVisible(
      sectionContext,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
      alignment: 0.05,
    );
  }

  Future<void> _loadReports() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> raw = prefs.getStringList(_reportsKey) ?? <String>[];
    final List<FloodReport> loaded = raw
        .map((String item) => jsonDecode(item) as Map<String, dynamic>)
        .map(FloodReport.fromJson)
        .toList();

    if (!mounted) {
      return;
    }

    setState(() {
      _reports
        ..clear()
        ..addAll(loaded.reversed);
    });
  }

  Future<void> _saveReports() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> serialized = _reports
        .reversed
        .map((FloodReport report) => jsonEncode(report.toJson()))
        .toList();
    await prefs.setStringList(_reportsKey, serialized);
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final FloodReport report = FloodReport(
      name: _nameController.text.trim(),
      address: _addressController.text.trim(),
      level: _selectedLevel ?? '',
      createdAt: DateTime.now(),
    );

    setState(() {
      _reports.insert(0, report);
      _selectedLevel = null;
      _nameController.clear();
      _addressController.clear();
    });

    await _saveReports();

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Report submitted successfully! Thank you for helping the community.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Column(
        children: <Widget>[
          _TopNav(
            onInfoTap: () => _scrollToSection(_infoKey),
            onReportTap: () => _scrollToSection(_reportKey),
            onContactsTap: () => _scrollToSection(_contactsKey),
          ),
          Expanded(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF0F172A), Color(0xFF1E293B)],
                ),
              ),
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1180),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _InfoSection(
                          sectionKey: _infoKey,
                          isEmbeddedVideoEnabled: widget.enableEmbeddedVideos,
                        ),
                        const SizedBox(height: 30),
                        _ReportSection(
                          sectionKey: _reportKey,
                          formKey: _formKey,
                          nameController: _nameController,
                          addressController: _addressController,
                          selectedLevel: _selectedLevel,
                          onLevelChanged: (String? value) {
                            setState(() => _selectedLevel = value);
                          },
                          onSubmit: _submitReport,
                        ),
                        const SizedBox(height: 30),
                        _ContactsAndFeedSection(
                          sectionKey: _contactsKey,
                          reports: _reports,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const _Footer(),
        ],
      ),
    );
  }
}

class _TopNav extends StatelessWidget {
  const _TopNav({
    required this.onInfoTap,
    required this.onReportTap,
    required this.onContactsTap,
  });

  final VoidCallback onInfoTap;
  final VoidCallback onReportTap;
  final VoidCallback onContactsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xF20F172A),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Colors.black54, blurRadius: 14, offset: Offset(0, 6)),
        ],
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: <Widget>[
              const _BrandTitle(),
              _NavItems(
                onInfoTap: onInfoTap,
                onReportTap: onReportTap,
                onContactsTap: onContactsTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandTitle extends StatelessWidget {
  const _BrandTitle();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.water_drop, color: Color(0xFF22D3EE), size: 28),
        SizedBox(width: 8),
        Text(
          'Flood Watch',
          style: TextStyle(
            color: Color(0xFF22D3EE),
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _NavItems extends StatelessWidget {
  const _NavItems({
    required this.onInfoTap,
    required this.onReportTap,
    required this.onContactsTap,
  });

  final VoidCallback onInfoTap;
  final VoidCallback onReportTap;
  final VoidCallback onContactsTap;

  @override
  Widget build(BuildContext context) {
    const TextStyle navStyle = TextStyle(
      color: Color(0xFFE2E8F0),
      fontWeight: FontWeight.w600,
    );

    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: <Widget>[
        _NavLink(icon: Icons.info_outline, label: 'Info', style: navStyle, onTap: onInfoTap),
        _NavLink(
            icon: Icons.summarize_outlined,
            label: 'Report',
            style: navStyle,
            onTap: onReportTap),
        _NavLink(
            icon: Icons.phone_in_talk_outlined,
            label: 'Contacts',
            style: navStyle,
            onTap: onContactsTap),
      ],
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({
    required this.icon,
    required this.label,
    required this.style,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 18, color: const Color(0xFFCBD5E1)),
            const SizedBox(width: 6),
            Text(label, style: style),
          ],
        ),
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.sectionKey,
    required this.isEmbeddedVideoEnabled,
  });

  final GlobalKey sectionKey;
  final bool isEmbeddedVideoEnabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: sectionKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const _SectionHeading(
            icon: Icons.menu_book_rounded,
            title: 'Information & Safety Guide',
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool twoColumn = constraints.maxWidth >= 900;
              if (twoColumn) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Expanded(child: _CausesAndTipsCard()),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _VideoCard(isEmbeddedVideoEnabled: isEmbeddedVideoEnabled),
                    ),
                  ],
                );
              }

              return Column(
                children: <Widget>[
                  const _CausesAndTipsCard(),
                  const SizedBox(height: 16),
                  _VideoCard(isEmbeddedVideoEnabled: isEmbeddedVideoEnabled),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const _FloodLevelsCard(),
        ],
      ),
    );
  }
}

class _CausesAndTipsCard extends StatelessWidget {
  const _CausesAndTipsCard();

  @override
  Widget build(BuildContext context) {
    return const _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardTitle(icon: Icons.help_outline, text: 'Bakit nangyayari ang Flood?'),
          SizedBox(height: 10),
          Text(
            'Ang pagbaha ay sanhi ng labis na pag-ulan, pagkasira ng kalikasan, '
            'baradong mga kanal, at pagtaas ng lebel ng tubig sa dagat o ilog.',
            style: TextStyle(color: Color(0xFFCBD5E1), height: 1.6),
          ),
          SizedBox(height: 20),
          _CardTitle(icon: Icons.lightbulb_outline, text: 'What to do during Flood?'),
          SizedBox(height: 10),
          _Bullet(text: 'Manatiling kalmado at makinig sa radyo o balita.'),
          _Bullet(text: 'Lumipat sa matataas na lugar kung kinakailangan.'),
          _Bullet(text: 'Huwag lumusong sa baha upang iwas sa sakit at kuryente.'),
          _Bullet(text: 'Ihanda ang Emergency Go Bag at mga dokumento.'),
          _Bullet(text: 'Patayin ang main switch ng kuryente sa bahay.'),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, color: Color(0xFFCBD5E1), size: 7),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Color(0xFFCBD5E1), height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.isEmbeddedVideoEnabled});

  final bool isEmbeddedVideoEnabled;

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _CardTitle(icon: Icons.medical_services_outlined, text: 'How to use Medical Kit'),
          const SizedBox(height: 12),
          _EmbeddedYoutubePlayer(
            videoId: 'vQMKQh8e8Q4',
            isEmbeddedVideoEnabled: isEmbeddedVideoEnabled,
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Tutorial on how to properly use medical kits.',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ),
          const SizedBox(height: 14),
          _EmbeddedYoutubePlayer(
            videoId: 'vQMKQh8e8Q4',
            isEmbeddedVideoEnabled: isEmbeddedVideoEnabled,
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Different kinds of flood levels.',
              style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmbeddedYoutubePlayer extends StatefulWidget {
  const _EmbeddedYoutubePlayer({
    required this.videoId,
    required this.isEmbeddedVideoEnabled,
  });

  final String videoId;
  final bool isEmbeddedVideoEnabled;

  @override
  State<_EmbeddedYoutubePlayer> createState() => _EmbeddedYoutubePlayerState();
}

class _EmbeddedYoutubePlayerState extends State<_EmbeddedYoutubePlayer> {
  YoutubePlayerController? _controller;

  @override
  void initState() {
    super.initState();
    if (widget.isEmbeddedVideoEnabled) {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: widget.videoId,
        autoPlay: false,
        params: const YoutubePlayerParams(
          showControls: true,
          showFullscreenButton: false,
          strictRelatedVideos: true,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isEmbeddedVideoEnabled) {
      return const _VideoFallback(label: 'Embedded YouTube video');
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: YoutubePlayerScaffold(
          controller: _controller!,
          builder: (BuildContext context, Widget player) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.black,
                border: Border.all(color: const Color(0xFF334155)),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: player,
            );
          },
        ),
      ),
    );
  }
}

class _VideoFallback extends StatelessWidget {
  const _VideoFallback({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.play_circle_outline, color: Colors.white70, size: 42),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloodLevelsCard extends StatelessWidget {
  const _FloodLevelsCard();

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Center(
            child: _CardTitle(icon: Icons.layers_outlined, text: 'Flood Levels Reference'),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool threeColumns = constraints.maxWidth >= 950;
              final bool twoColumns = constraints.maxWidth >= 650;
              final double itemWidth = threeColumns
                  ? (constraints.maxWidth - 24) / 3
                  : twoColumns
                      ? (constraints.maxWidth - 12) / 2
                      : constraints.maxWidth;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  SizedBox(
                    width: itemWidth,
                    child: const _LevelCard(
                      icon: Icons.check_circle,
                      title: 'Level 1: Green',
                      subtitle: 'Gutter Level / Half Knee',
                      detail: 'Passable to all types of vehicles',
                      colors: <Color>[Color(0xFF10B981), Color(0xFF059669)],
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: const _LevelCard(
                      icon: Icons.warning_amber_rounded,
                      title: 'Level 2: Yellow',
                      subtitle: 'Half Tire Level / Knee Level',
                      detail: 'Not passable to light vehicles',
                      colors: <Color>[Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: const _LevelCard(
                      icon: Icons.cancel,
                      title: 'Level 3: Red',
                      subtitle: 'Tire / Waist / Chest Level',
                      detail: 'Not passable to ALL vehicles',
                      colors: <Color>[Color(0xFFEF4444), Color(0xFFDC2626)],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.colors,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String detail;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(colors: colors),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, color: Colors.white, size: 42),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _ReportSection extends StatelessWidget {
  const _ReportSection({
    required this.sectionKey,
    required this.formKey,
    required this.nameController,
    required this.addressController,
    required this.selectedLevel,
    required this.onLevelChanged,
    required this.onSubmit,
  });

  final GlobalKey sectionKey;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController addressController;
  final String? selectedLevel;
  final ValueChanged<String?> onLevelChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: sectionKey,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionHeading(
          icon: Icons.assignment_outlined,
          title: 'Emergency Reporting Form',
        ),
        const SizedBox(height: 16),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: _GlassCard(
              child: Form(
                key: formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const _FieldLabel('Your Name'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: nameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Enter your full name'),
                      validator: (String? value) =>
                          (value == null || value.trim().isEmpty) ? 'Name is required' : null,
                    ),
                    const SizedBox(height: 14),
                    const _FieldLabel('Address / Location'),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: addressController,
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('Brgy, City, Province'),
                      validator: (String? value) => (value == null || value.trim().isEmpty)
                          ? 'Address is required'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    const _FieldLabel('Current Water Level'),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: selectedLevel,
                      dropdownColor: const Color(0xFF1E293B),
                      style: const TextStyle(color: Colors.white),
                      decoration: _fieldDecoration('-- Select Level --'),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(
                          value: 'Green - Gutter / Half Knee (Passable)',
                          child: Text('🟢 Level 1 - Passable'),
                        ),
                        DropdownMenuItem(
                          value: 'Yellow - Half Tire / Knee (Light Vehicles No)',
                          child: Text('🟡 Level 2 - Light vehicles blocked'),
                        ),
                        DropdownMenuItem(
                          value: 'Red - Tire / Waist / Chest (All No)',
                          child: Text('🔴 Level 3 - All vehicles blocked'),
                        ),
                      ],
                      onChanged: onLevelChanged,
                      validator: (String? value) => value == null ? 'Please select a level' : null,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0891B2),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        onPressed: onSubmit,
                        icon: const Icon(Icons.send),
                        label: const Text('SUBMIT REPORT'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      ),
    );
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      filled: true,
      fillColor: const Color(0xFF1E293B),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF475569)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF22D3EE)),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Color(0xFFE2E8F0),
      ),
    );
  }
}

class _ContactsAndFeedSection extends StatelessWidget {
  const _ContactsAndFeedSection({
    required this.sectionKey,
    required this.reports,
  });

  final GlobalKey sectionKey;
  final List<FloodReport> reports;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: sectionKey,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SectionHeading(
          icon: Icons.support_agent,
          title: 'Emergency Contacts & Live Reports',
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool twoColumn = constraints.maxWidth >= 900;
            if (twoColumn) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Expanded(child: _ContactsCard()),
                  const SizedBox(width: 16),
                  Expanded(child: _LiveFeedCard(reports: reports)),
                ],
              );
            }

            return Column(
              children: <Widget>[
                const _ContactsCard(),
                const SizedBox(height: 16),
                _LiveFeedCard(reports: reports),
              ],
            );
          },
        ),
      ],
      ),
    );
  }
}

class _ContactsCard extends StatelessWidget {
  const _ContactsCard();

  @override
  Widget build(BuildContext context) {
    return const _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardTitle(icon: Icons.phone, text: 'Important Numbers (Batangas)'),
          SizedBox(height: 14),
          _ContactTile(icon: Icons.shield_outlined, title: 'PNP Batangas', value: '(043) 123-4567'),
          _ContactTile(icon: Icons.local_fire_department_outlined, title: 'Fire Station', value: '(043) 987-6543'),
          _ContactTile(icon: Icons.local_hospital_outlined, title: 'Red Cross', value: '143'),
          _ContactTile(icon: Icons.home_work_outlined, title: 'MMDA / Disaster', value: '(02) 888-8888'),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: const Color(0xFFEF4444)),
          const SizedBox(width: 10),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '$title: ',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: value,
                    style: const TextStyle(color: Color(0xFFE2E8F0)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveFeedCard extends StatelessWidget {
  const _LiveFeedCard({required this.reports});

  final List<FloodReport> reports;

  Color _levelTextColor(String level) {
    if (level.contains('Red')) {
      return const Color(0xFFF87171);
    }
    if (level.contains('Yellow')) {
      return const Color(0xFFFACC15);
    }
    return const Color(0xFF4ADE80);
  }

  Color _levelBorderColor(String level) {
    if (level.contains('Red')) {
      return const Color(0xFFDC2626);
    }
    if (level.contains('Yellow')) {
      return const Color(0xFFD97706);
    }
    return const Color(0xFF059669);
  }

  @override
  Widget build(BuildContext context) {
    return _GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _CardTitle(icon: Icons.campaign_outlined, text: 'Live Situation Feed'),
          const SizedBox(height: 12),
          if (reports.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'No reports submitted yet. Be the first to report!',
                  style: TextStyle(color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: reports.length,
                separatorBuilder: (BuildContext context, int index) => const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int index) {
                  final FloodReport report = reports[index];
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xCC1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border(
                        left: BorderSide(color: _levelBorderColor(report.level), width: 4),
                        top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                        right: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              report.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              _formatDate(report.createdAt),
                              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.location_on_outlined,
                                color: Color(0xFF22D3EE), size: 16),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                report.address,
                                style: const TextStyle(color: Color(0xFFCBD5E1)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          report.level,
                          style: TextStyle(
                            color: _levelTextColor(report.level),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime value) {
    final DateTime local = value.toLocal();
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final String month = twoDigits(local.month);
    final String day = twoDigits(local.day);
    final String hour = twoDigits(local.hour);
    final String minute = twoDigits(local.minute);
    return '${local.year}-$month-$day $hour:$minute';
  }
}

class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xB31E293B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, color: const Color(0xFF67E8F9)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF7DD3FC),
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: <Widget>[
          Icon(icon, color: const Color(0xFF22D3EE), size: 30),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(
        color: Color(0xFF020617),
        border: Border(
          top: BorderSide(color: Color(0xFF1E293B)),
        ),
      ),
      child: const Center(
        child: Text(
          '© 2026 Batangas Flood Watch. Stay Safe Everyone.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      ),
    );
  }
}
