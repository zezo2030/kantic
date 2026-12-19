import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/utils/api_json.dart';

const _ember = Color(0xFFE10000);
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);

/// One entry of `GET /rewards/referral-goals`: bring [goal] new customers.
class ReferralGoal {
  ReferralGoal(Map<String, dynamic> j)
    : description = j['description']?.toString() ?? '',
      goal = toInt(j['goal']) ?? 1,
      count = toInt(j['count']) ?? 0,
      earned = toInt(j['earned']) ?? 0;

  final String description;
  final int goal;
  final int count;

  /// How many times this reward was already earned.
  final int earned;

  double get progress => goal <= 0 ? 0 : (count / goal).clamp(0, 1).toDouble();
}

/// The invite rewards set in the dashboard, with this user's progress. Hidden
/// when there are none or they cannot be loaded.
class ReferralGoals extends StatefulWidget {
  const ReferralGoals({super.key});

  @override
  State<ReferralGoals> createState() => _ReferralGoalsState();
}

class _ReferralGoalsState extends State<ReferralGoals> {
  late final Future<List<ReferralGoal>> _future = _load();

  Future<List<ReferralGoal>> _load() async {
    final res = await DioClient.instance.get(
      '${ApiConstants.baseUrl}/rewards/referral-goals',
    );
    final d = res.data;
    return asJsonList(d is Map ? d['data'] : d).map(ReferralGoal.new).toList();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ReferralGoal>>(
      future: _future,
      builder: (context, snap) => Column(
        children: [
          for (final g in snap.data ?? const <ReferralGoal>[])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _GoalCard(g),
            ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.g);

  final ReferralGoal g;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _peach, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎯', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  g.description,
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: g.progress,
              minHeight: 8,
              color: _ember,
              backgroundColor: _peach,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              'referral_goal_progress'.tr(args: ['${g.count}', '${g.goal}']),
              if (g.earned > 0)
                'referral_goal_earned'.tr(args: ['${g.earned}']),
            ].join(' • '),
            style: const TextStyle(
              fontFamily: 'MontserratArabic',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _brown,
            ),
          ),
        ],
      ),
    );
  }
}
