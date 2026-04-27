import 'package:flutter/material.dart';

import '../constants/colors.dart';

class AlertAction {
  const AlertAction({
    required this.label,
    required this.color,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;
  final IconData? icon;
}

class AlertItem extends StatelessWidget {
  const AlertItem({
    super.key,
    required this.severity,
    required this.location,
    required this.meta,
    required this.badgeBg,
    required this.badgeText,
    required this.actions,
    required this.onTap,
    this.showDivider = true,
  });

  final String severity;
  final String location;
  final String meta;
  final Color badgeBg;
  final Color badgeText;
  final List<AlertAction> actions;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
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
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    severity,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: badgeText,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    location,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              meta,
              style: const TextStyle(
                fontSize: 11,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: actions.map((AlertAction action) {
                final Widget actionButton = action.icon == null
                    ? TextButton(
                        onPressed: action.onPressed,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          action.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: action.color,
                            letterSpacing: 0.5,
                          ),
                        ),
                      )
                    : TextButton.icon(
                        onPressed: action.onPressed,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 28),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: action.color,
                        ),
                        icon: Icon(action.icon, size: 14, color: action.color),
                        label: Text(
                          action.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: action.color,
                            letterSpacing: 0.5,
                          ),
                        ),
                      );

                return Container(
                  decoration: BoxDecoration(
                    color: action.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: actionButton,
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
