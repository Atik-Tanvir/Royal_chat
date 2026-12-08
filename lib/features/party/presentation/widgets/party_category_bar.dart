import 'package:flutter/material.dart';

class PartyCategoryBar extends StatelessWidget {
  final String selectedCategory;
  final Function(String) onSelectCategory;
  final Map<String, int> playerCounts;
  final Map<String, int> roomCounts;
  final ValueChanged<String?>? onHoverCategory;

  const PartyCategoryBar({
    super.key,
    required this.selectedCategory,
    required this.onSelectCategory,
    this.playerCounts = const {},
    this.roomCounts = const {},
    this.onHoverCategory,
  });

  static const List<Map<String, dynamic>> _categories = [
    {
      'name': 'All',
      'label': 'All',
      'icon': Icons.grid_view_rounded,
      'color': Color(0xFF00E5A3),
    },
    {
      'name': 'Ludo',
      'label': 'Ludo',
      'icon': Icons.casino_rounded,
      'color': Color(0xFF8B5CF6),
    },
    {
      'name': 'Lucky Race',
      'label': 'Race',
      'icon': Icons.sports_motorsports_rounded,
      'color': Color(0xFFFFB800),
    },
    {
      'name': 'Bucket Spin',
      'label': 'Bucket',
      'icon': Icons.donut_large_rounded,
      'color': Color(0xFFFF6B6B),
    },
    {
      'name': 'Balloon Sky',
      'label': 'Balloon',
      'icon': Icons.rocket_launch_rounded,
      'color': Color(0xFFFF3366),
    },
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 78,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          final String name = cat['name'] as String;
          final String label = cat['label'] as String;
          final IconData icon = cat['icon'] as IconData;
          final Color color = cat['color'] as Color;
          final bool isSelected = selectedCategory == name;
          final int players = playerCounts[name] ?? 0;
          final int rooms = roomCounts[name] ?? 0;

          final String tooltipMessage = name == 'All'
              ? 'All Games • $players playing across $rooms rooms'
              : '$name • $players playing in $rooms live rooms';

          return Tooltip(
            message: tooltipMessage,
            waitDuration: const Duration(milliseconds: 120),
            child: MouseRegion(
              onEnter: (_) => onHoverCategory?.call(name),
              onExit: (_) => onHoverCategory?.call(null),
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelectCategory(name),
                child: SizedBox(
                  width: 58,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 56,
                        height: 54,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [color.withValues(alpha: 0.9), color],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                border: Border.all(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.3),
                                  width: isSelected ? 2.5 : 1,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: color.withValues(alpha: 0.6),
                                          blurRadius: 8,
                                          spreadRadius: 2,
                                        ),
                                      ]
                                    : [],
                              ),
                              child: Center(
                                child: Icon(
                                  icon,
                                  color: Colors.white,
                                  size: 25,
                                ),
                              ),
                            ),
                            if (players > 0)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0A1D16),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: color.withValues(alpha: 0.9),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.4),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '$players',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                          fontSize: 10,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
