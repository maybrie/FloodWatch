import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../auth_service.dart';
import 'app_palette.dart';
import '../services/safety_utility_service.dart';

class InfoSafetyGuidePage extends StatefulWidget {
  const InfoSafetyGuidePage({super.key});

  @override
  State<InfoSafetyGuidePage> createState() => _InfoSafetyGuidePageState();
}

class _InfoSafetyGuidePageState extends State<InfoSafetyGuidePage> {
  int? _expandedIndex;
  String _username = '';
  bool _isChecklistLoading = true;
  bool _isSavingChecklist = false;
  bool _checklistDirty = false;
  bool _reminderEnabled = false;
  Map<String, bool> _checklistState = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _loadUtilityData();
  }

  Future<void> _loadUtilityData() async {
    try {
      final String? session = await AuthService().getCurrentSession();
      final String username = session ?? '';
      if (username.isEmpty) {
        if (!mounted) {
          return;
        }
        setState(() {
          _checklistState = <String, bool>{
            for (final ChecklistItem item in EmergencyChecklistService.defaultItems) item.id: false,
          };
          _isChecklistLoading = false;
        });
        return;
      }

      final Map<String, bool> checklist = await EmergencyChecklistService.loadState(username);
      final bool reminderEnabled = await EmergencyChecklistService.loadReminderEnabled(username);

      if (!mounted) {
        return;
      }

      setState(() {
        _username = username;
        _checklistState = checklist;
        _reminderEnabled = reminderEnabled;
        _isChecklistLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _checklistState = <String, bool>{
          for (final ChecklistItem item in EmergencyChecklistService.defaultItems) item.id: false,
        };
        _reminderEnabled = false;
        _isChecklistLoading = false;
      });
    }
  }

  void _toggle(int index) {
    setState(() {
      _expandedIndex = _expandedIndex == index ? null : index;
    });
  }

  Future<void> _toggleChecklist(String itemId, bool value) async {
    if (_username.isEmpty) {
      return;
    }
    final Map<String, bool> next = <String, bool>{..._checklistState, itemId: value};
    setState(() {
      _checklistState = next;
      _checklistDirty = true;
    });
  }

  Future<void> _saveChecklist() async {
    if (_username.isEmpty || !_checklistDirty || _isSavingChecklist) {
      return;
    }

    setState(() => _isSavingChecklist = true);
    await EmergencyChecklistService.saveState(_username, _checklistState);

    if (!mounted) {
      return;
    }

    setState(() {
      _isSavingChecklist = false;
      _checklistDirty = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Go bag checklist saved.')),
    );
  }

  Future<void> _setReminder(bool enabled) async {
    if (_username.isEmpty) {
      return;
    }
    setState(() {
      _reminderEnabled = enabled;
    });
    await EmergencyChecklistService.setReminderEnabled(_username, enabled);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enabled
              ? 'Season reminder enabled. We will remind you before typhoon season.'
              : 'Season reminder disabled.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Information Safety Guide',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Verify information before sharing and follow trusted emergency advisories.',
                style: TextStyle(color: AppPalette.slate, fontSize: 14),
              ),
              const SizedBox(height: 16),
              _GuideAccordion(
                icon: Icons.help_outline,
                title: 'Why Flood Happens?',
                expanded: _expandedIndex == 0,
                onTap: () => _toggle(0),
                child: const _FloodCauseContent(),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.lightbulb_outline,
                title: 'What to Do During Flood?',
                expanded: _expandedIndex == 1,
                onTap: () => _toggle(1),
                child: const _FloodTipsContent(),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.medical_services_outlined,
                title: 'How to Use Medical Kit (YouTube)',
                expanded: _expandedIndex == 2,
                onTap: () => _toggle(2),
                child: const _MedicalKitVideoContent(),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.check_circle_outline,
                title: 'Emergency Go Bag Checklist',
                expanded: _expandedIndex == 3,
                onTap: () => _toggle(3),
                child: _EmergencyChecklistContent(
                  isLoading: _isChecklistLoading,
                  state: _checklistState,
                  isSaving: _isSavingChecklist,
                  isDirty: _checklistDirty,
                  reminderEnabled: _reminderEnabled,
                  onToggle: _toggleChecklist,
                  onSaveChecklist: _saveChecklist,
                  onReminderChanged: _setReminder,
                ),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.verified_user_outlined,
                title: 'Use Official Sources',
                expanded: _expandedIndex == 4,
                onTap: () => _toggle(4),
                child: const _GuideParagraph(
                  text:
                      'Check LGU pages, PAGASA, and national disaster agencies before reposting alerts.',
                ),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.fact_check_outlined,
                title: 'Cross-check Flood Claims',
                expanded: _expandedIndex == 5,
                onTap: () => _toggle(5),
                child: const _GuideParagraph(
                  text:
                      'Compare time, location, and media evidence with at least one additional source.',
                ),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.image_search_outlined,
                title: 'Review Photos Carefully',
                expanded: _expandedIndex == 6,
                onTap: () => _toggle(6),
                child: const _GuideParagraph(
                  text:
                      'Reverse search suspicious images and avoid sharing old photos as current events.',
                ),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.lock_outline,
                title: 'Protect Personal Data',
                expanded: _expandedIndex == 7,
                onTap: () => _toggle(7),
                child: const _GuideParagraph(
                  text:
                      'Do not post exact home addresses, phone numbers, or children\'s names in public reports.',
                ),
              ),
              const SizedBox(height: 10),
              _GuideAccordion(
                icon: Icons.campaign_outlined,
                title: 'Report Misinformation',
                expanded: _expandedIndex == 8,
                onTap: () => _toggle(8),
                child: const _GuideParagraph(
                  text:
                      'Flag harmful posts and redirect people to official emergency channels.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideAccordion extends StatelessWidget {
  const _GuideAccordion({
    required this.icon,
    required this.title,
    required this.expanded,
    required this.onTap,
    required this.child,
  });

  final IconData icon;
  final String title;
  final bool expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.teal.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppPalette.teal.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: AppPalette.teal, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    duration: const Duration(milliseconds: 200),
                    turns: expanded ? 0.5 : 0,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: AppPalette.slate.withValues(alpha: 0.95),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: child,
            ),
            crossFadeState: expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }
}

class _GuideParagraph extends StatelessWidget {
  const _GuideParagraph({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppPalette.slate,
        fontSize: 13,
        height: 1.45,
      ),
    );
  }
}

class _FloodCauseContent extends StatelessWidget {
  const _FloodCauseContent();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Ang pagbaha ay sanhi ng labis na pag-ulan, pagkasira ng kalikasan, '
      'baradong mga kanal, at pagtaas ng lebel ng tubig sa dagat o ilog.',
      style: TextStyle(
        color: AppPalette.slate,
        fontSize: 13,
        height: 1.5,
      ),
    );
  }
}

class _FloodTipsContent extends StatelessWidget {
  const _FloodTipsContent();

  @override
  Widget build(BuildContext context) {
    const List<String> tips = <String>[
      'Manatiling kalmado at makinig sa radyo o balita.',
      'Lumipat sa matataas na lugar kung kinakailangan.',
      'Huwag lumusong sa baha upang iwas sa sakit at kuryente.',
      'Ihanda ang Emergency Go Bag at mga dokumento.',
      'Patayin ang main switch ng kuryente sa bahay.',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: tips
          .map(
            (String item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(Icons.circle, size: 7, color: AppPalette.slate),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(color: AppPalette.slate, fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}

class _MedicalKitVideoContent extends StatelessWidget {
  const _MedicalKitVideoContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _InlineYoutubePlayer(videoId: 'vQMKQh8e8Q4'),
        SizedBox(height: 8),
        Text(
          'Tutorial on how to properly use medical kits.',
          style: TextStyle(color: AppPalette.slate, fontSize: 12),
        ),
      ],
    );
  }
}

class _InlineYoutubePlayer extends StatefulWidget {
  const _InlineYoutubePlayer({required this.videoId});

  final String videoId;

  @override
  State<_InlineYoutubePlayer> createState() => _InlineYoutubePlayerState();
}

class _InlineYoutubePlayerState extends State<_InlineYoutubePlayer> {
  late final YoutubePlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: YoutubePlayerScaffold(
          controller: _controller,
          builder: (BuildContext context, Widget player) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppPalette.teal.withValues(alpha: 0.25)),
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

class _EmergencyChecklistContent extends StatelessWidget {
  const _EmergencyChecklistContent({
    required this.isLoading,
    required this.state,
    required this.isSaving,
    required this.isDirty,
    required this.reminderEnabled,
    required this.onToggle,
    required this.onSaveChecklist,
    required this.onReminderChanged,
  });

  final bool isLoading;
  final Map<String, bool> state;
  final bool isSaving;
  final bool isDirty;
  final bool reminderEnabled;
  final Future<void> Function(String itemId, bool value) onToggle;
  final Future<void> Function() onSaveChecklist;
  final Future<void> Function(bool enabled) onReminderChanged;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: CircularProgressIndicator(color: AppPalette.teal),
        ),
      );
    }

    final int done = EmergencyChecklistService.countDone(state);
    final int total = EmergencyChecklistService.defaultItems.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Prepared items: $done / $total',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        ...EmergencyChecklistService.defaultItems.map(
          (ChecklistItem item) {
            return CheckboxListTile(
              value: state[item.id] == true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppPalette.teal,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (bool? checked) {
                onToggle(item.id, checked ?? false);
              },
              title: Text(
                item.label,
                style: const TextStyle(color: AppPalette.slate, fontSize: 13),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppPalette.teal,
              foregroundColor: AppPalette.navy,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: (!isDirty || isSaving) ? null : onSaveChecklist,
            icon: Icon(isSaving ? Icons.autorenew : Icons.save_outlined),
            label: Text(isSaving ? 'Saving...' : 'Save Checklist'),
          ),
        ),
        const Divider(color: Color(0x334A5F75)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: AppPalette.teal,
          value: reminderEnabled,
          onChanged: (bool enabled) {
            onReminderChanged(enabled);
          },
          title: const Text(
            'Season reminder notification',
            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'Get reminded before typhoon season to review your go bag.',
            style: TextStyle(color: AppPalette.slate, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
