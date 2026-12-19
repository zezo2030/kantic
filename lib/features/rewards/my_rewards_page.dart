import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/routes/app_route_generator.dart';
import '../../core/utils/api_json.dart';

const _violet = Color(0xFF7C4DFF);

/// One entry of `GET /rewards/mine`: a kept reward or a gift received.
class MyReward {
  MyReward(Map<String, dynamic> j)
    : label = j['label']?.toString() ?? '',
      name = j['name']?.toString() ?? '',
      received = j['received'] == true,
      senderName = j['senderName']?.toString(),
      message = j['message']?.toString(),
      code = j['code']?.toString(),
      bookingId = j['bookingId']?.toString(),
      used = j['used'] == true,
      walletAmount = toDouble(j['walletAmount']),
      expired = j['expired'] == true,
      expiresAt = parseDate(j['expiresAt']);

  final String label;
  final String name;
  final bool received;
  final String? senderName;
  final String? message;
  final String? code;
  final String? bookingId;
  final bool used;

  /// Credited to the wallet already; null for tickets and coupons.
  final double? walletAmount;
  final bool expired;
  final DateTime? expiresAt;
}

/// «مكافآتي»: personal coupons and free tickets earned by purchases, and
/// rewards friends gifted to this number. Coupons apply automatically at checkout.
class MyRewardsPage extends StatefulWidget {
  const MyRewardsPage({super.key});

  @override
  State<MyRewardsPage> createState() => _MyRewardsPageState();
}

class _MyRewardsPageState extends State<MyRewardsPage> {
  late Future<List<MyReward>> _future = _load();

  Future<List<MyReward>> _load() async {
    final res = await DioClient.instance.get(
      '${ApiConstants.baseUrl}/rewards/mine',
    );
    final d = res.data;
    return asJsonList(d is Map ? d['data'] : d).map(MyReward.new).toList();
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next.catchError((_) => <MyReward>[]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('my_rewards'.tr())),
      body: FutureBuilder<List<MyReward>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _Message(
              icon: Iconsax.warning_2,
              text: 'unknown_error'.tr(),
              action: TextButton(
                onPressed: _refresh,
                child: Text('retry'.tr()),
              ),
            );
          }
          final items = snap.data ?? const [];
          return RefreshIndicator(
            onRefresh: _refresh,
            child: items.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 120),
                      _Message(
                        icon: Iconsax.gift,
                        text: 'my_rewards_empty'.tr(),
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _RewardCard(items[i]),
                  ),
          );
        },
      ),
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard(this.r);

  final MyReward r;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final credited = r.walletAmount != null;
    final active = credited || (!r.used && !r.expired);
    final (statusText, statusColor) = credited
        ? (
            'reward_wallet_credited'.tr(
              args: [r.walletAmount!.toStringAsFixed(2)],
            ),
            Colors.green,
          )
        : r.used
        ? ('reward_used'.tr(), Colors.grey)
        : r.expired
        ? ('reward_expired'.tr(), Colors.red)
        : (
            'reward_valid_until'.tr(
              args: [
                r.expiresAt != null
                    ? DateFormat('yyyy-MM-dd').format(r.expiresAt!)
                    : '—',
              ],
            ),
            Colors.green,
          );

    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _violet.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Iconsax.gift, color: _violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.label,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (r.name.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r.name, style: theme.textTheme.bodySmall),
              ),
            if (r.received) ...[
              const SizedBox(height: 8),
              Text(
                'reward_gift_from'.tr(
                  args: [r.senderName ?? 'reward_a_friend'.tr()],
                ),
                style: const TextStyle(
                  color: _violet,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (r.message != null && r.message!.isNotEmpty)
                Text('«${r.message}»', style: theme.textTheme.bodyMedium),
            ],
            if (r.code != null && r.code!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      active
                          ? 'reward_auto_applied'.tr()
                          : '${'coupon_code'.tr()}: ${r.code}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.code!));
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('copied'.tr())));
                    },
                    icon: const Icon(Iconsax.copy, size: 16),
                    label: Text('\u2066${r.code}\u2069'),
                  ),
                ],
              ),
            ],
            if (r.bookingId != null && r.bookingId!.isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.bookingDetails,
                  arguments: {'bookingId': r.bookingId},
                ),
                icon: const Icon(Iconsax.ticket, size: 18),
                label: Text('reward_view_ticket'.tr()),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: _violet),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            ?action,
          ],
        ),
      ),
    );
  }
}
