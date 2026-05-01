import 'package:flutter/material.dart';

import 'app_palette.dart';

class ContactsPage extends StatelessWidget {
  const ContactsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final List<_ContactTileData> contacts = <_ContactTileData>[
      const _ContactTileData(label: 'NDRRMC Hotline', number: '911-1406'),
      const _ContactTileData(label: 'City Disaster Office', number: '(02) 8709-1400'),
      const _ContactTileData(label: 'Rescue Team', number: '0917-800-1122'),
      const _ContactTileData(label: 'Barangay Emergency Desk', number: '0945-233-5566'),
    ];

    return Scaffold(
      backgroundColor: AppPalette.navy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Emergency Contacts',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Call the nearest response team immediately during floods.',
                style: TextStyle(color: AppPalette.slate.withValues(alpha: 0.9)),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  itemCount: contacts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (BuildContext context, int index) {
                    return _ContactTile(data: contacts[index]);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactTileData {
  const _ContactTileData({required this.label, required this.number});

  final String label;
  final String number;
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.data});

  final _ContactTileData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppPalette.navySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.teal.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppPalette.teal.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.phone, color: AppPalette.teal, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  data.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.number,
                  style: TextStyle(
                    color: AppPalette.slate.withValues(alpha: 0.95),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Dial ${data.number} using your phone app.'),
                ),
              );
            },
            icon: const Icon(Icons.call, color: AppPalette.teal),
          ),
        ],
      ),
    );
  }
}
