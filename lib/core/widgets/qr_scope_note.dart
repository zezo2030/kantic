import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../utils/qr_scope.dart';

/// Tells the customer, before buying, which branches will accept the QR.
class QrScopeNote extends StatelessWidget {
  const QrScopeNote({super.key, required this.scope});

  final QrScope scope;

  @override
  Widget build(BuildContext context) {
    final text = scope.allBranches
        ? 'qr_scope_all'.tr()
        : 'qr_scope_group'.tr(
            args: [
              scope.names(arabic: context.locale.languageCode == 'ar'),
            ],
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('📍', style: TextStyle(fontSize: 15)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
