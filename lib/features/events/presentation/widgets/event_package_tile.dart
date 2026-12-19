import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../../domain/entities/event_package.dart';

const _ember = Color(0xFFE10000);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);

/// One selectable package in the event booking form.
class EventPackageTile extends StatelessWidget {
  const EventPackageTile({
    super.key,
    required this.package,
    required this.selected,
    required this.onTap,
  });

  final EventPackage package;
  final bool selected;
  final VoidCallback onTap;

  TextStyle _font(double size, FontWeight weight, Color color) => TextStyle(
    fontFamily: 'MontserratArabic',
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.4,
  );

  String _money(num v) => v % 1 == 0 ? '${v.toInt()}' : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final p = package;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1E0) : const Color(0xFFFFF6EC),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? _ember : const Color(0xFFFFE3C7),
              width: 2,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected ? Icons.check_circle : Icons.circle_outlined,
                    color: selected ? _ember : _brown,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(p.name, style: _font(15, FontWeight.w900, _ink)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_money(p.basePrice)} ${'currency'.tr()}',
                    style: _font(16, FontWeight.w900, _ember),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'event_package_includes'.tr(args: ['${p.includedPersons}']),
                style: _font(13, FontWeight.w700, _ink),
              ),
              if (p.description != null)
                Text(p.description!, style: _font(12, FontWeight.w500, _brown)),
              for (final item in p.items)
                Text('✓ $item', style: _font(13, FontWeight.w600, _brown)),
              if (p.extraPersonPrice > 0 && p.maxPersons > p.includedPersons)
                Text(
                  'event_package_extra_child'.tr(
                    args: [_money(p.extraPersonPrice)],
                  ),
                  style: _font(12, FontWeight.w600, _brown),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
