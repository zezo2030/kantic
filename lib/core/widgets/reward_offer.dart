import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

import '../network/dio_client.dart';
import '../constants/api_constants.dart';
import '../utils/api_json.dart';
import '../utils/saudi_phone_utils.dart';

const _violet = Color(0xFF7C4DFF);

/// The keep/gift choice for the purchase on screen. The payment datasource
/// sends it with `POST /payments/intent`; [RewardChoiceCard] sets and clears it.
abstract final class RewardChoice {
  static Map<String, dynamic>? pending;
}

/// The `reward` field of `POST /payments/intent`. A gift without a name or a
/// valid Saudi mobile goes out as "keep" (the server falls back the same way),
/// so a half-filled form never blocks the payment.
Map<String, dynamic> rewardChoicePayload({
  required String choice,
  required String name,
  required String phone,
  String message = '',
}) {
  final e164 = SaudiPhoneUtils.toE164(phone);
  if (choice != 'gift' ||
      name.trim().isEmpty ||
      !SaudiPhoneUtils.isValidSaudiMobile(e164)) {
    return {'choice': 'keep'};
  }
  return {
    'choice': 'gift',
    'name': name.trim(),
    'phone': e164,
    if (message.trim().isNotEmpty) 'message': message.trim(),
  };
}

/// The reward a purchase earns (`POST /rewards/preview`).
class RewardPreview {
  const RewardPreview({
    required this.label,
    required this.beneficiary,
    required this.validityDays,
    this.isWallet = false,
    this.giftNewUsersOnly = false,
    this.giftPhoneIsNew,
  });

  final String label;

  /// `self` | `gift` | `both`.
  final String beneficiary;
  final int validityDays;

  /// Credit added to the buyer's wallet: nothing to expire.
  final bool isWallet;

  /// Giftable only to a number without an account.
  final bool giftNewUsersOnly;

  /// Whether the typed number is new; null until a full number was checked.
  final bool? giftPhoneIsNew;

  bool get canKeep => beneficiary != 'gift';
  bool get canGift => beneficiary != 'self';

  static RewardPreview? fromJson(Map<String, dynamic> data) {
    final r = asJsonMap(data['reward']);
    if (r.isEmpty) return null;
    return RewardPreview(
      label: r['label']?.toString() ?? r['name']?.toString() ?? '',
      beneficiary: r['beneficiary']?.toString() ?? 'self',
      validityDays: toInt(r['validityDays']) ?? 30,
      isWallet: r['rewardType']?.toString().startsWith('wallet_') ?? false,
      giftNewUsersOnly: r['giftNewUsersOnly'] == true,
      giftPhoneIsNew: r['giftPhoneIsNew'] as bool?,
    );
  }
}

/// Shown on checkout pages: the reward this purchase earns, and the choice to
/// keep it or gift it to someone. Hidden when the purchase earns nothing.
class RewardChoiceCard extends StatefulWidget {
  const RewardChoiceCard({
    super.key,
    required this.branchId,
    required this.productType,
    required this.quantity,
    required this.amount,
    this.productId,
    this.enabled = true,
  });

  final String? branchId;

  /// `ticket|offer|subscription|event|trip`.
  final String productType;
  final String? productId;
  final int quantity;
  final double amount;
  final bool enabled;

  @override
  State<RewardChoiceCard> createState() => _RewardChoiceCardState();
}

class _RewardChoiceCardState extends State<RewardChoiceCard> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
  RewardPreview? _reward;
  String _choice = 'keep';
  int _request = 0;
  String? _checkedPhone;

  @override
  void initState() {
    super.initState();
    RewardChoice.pending = null;
    _load();
  }

  @override
  void didUpdateWidget(covariant RewardChoiceCard old) {
    super.didUpdateWidget(old);
    if (old.branchId != widget.branchId ||
        old.productType != widget.productType ||
        old.productId != widget.productId ||
        old.quantity != widget.quantity ||
        old.amount != widget.amount) {
      _load();
    }
  }

  @override
  void dispose() {
    RewardChoice.pending = null;
    _name.dispose();
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final branchId = widget.branchId;
    final request = ++_request;
    final giftPhone = (_reward?.giftNewUsersOnly ?? false) ? _giftPhone : null;
    RewardPreview? reward;
    if (branchId != null && branchId.isNotEmpty) {
      try {
        final res = await DioClient.instance.post(
          '${ApiConstants.baseUrl}/rewards/preview',
          data: {
            'branchId': branchId,
            'productType': widget.productType,
            if (widget.productId != null && widget.productId!.isNotEmpty)
              'productId': widget.productId,
            'quantity': widget.quantity < 1 ? 1 : widget.quantity,
            'amount': widget.amount,
            'giftPhone': ?giftPhone,
          },
        );
        reward = RewardPreview.fromJson(unwrapData(res.data));
      } catch (_) {
        // Visitors (no token) and network errors: no reward card.
      }
    }
    if (!mounted || request != _request) return;
    setState(() {
      _reward = reward;
      if (reward != null && !reward.canKeep) _choice = 'gift';
      if (reward != null && !reward.canGift) _choice = 'keep';
    });
    _sync();
  }

  /// The typed number in E.164, or null while it is not a valid mobile.
  String? get _giftPhone {
    final phone = SaudiPhoneUtils.toE164(_phone.text);
    return SaudiPhoneUtils.isValidSaudiMobile(phone) ? phone : null;
  }

  /// Rechecks a "new users only" gift each time the number changes.
  void _phoneChanged() {
    final phone = _giftPhone;
    if (phone == _checkedPhone || !(_reward?.giftNewUsersOnly ?? false)) return;
    _checkedPhone = phone;
    _load();
  }

  bool get _giftReady =>
      rewardChoicePayload(
        choice: 'gift',
        name: _name.text,
        phone: _phone.text,
      )['choice'] ==
      'gift';

  void _sync() {
    RewardChoice.pending = _reward == null
        ? null
        : rewardChoicePayload(
            choice: _choice,
            name: _name.text,
            phone: _phone.text,
            message: _message.text,
          );
  }

  void _setChoice(String choice) {
    setState(() => _choice = choice);
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final reward = _reward;
    if (reward == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final gift = _choice == 'gift';
    final phoneTyped = _phone.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _violet.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _violet.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Iconsax.gift, color: _violet, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'reward_earned_title'.tr(),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: _violet,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reward.label,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            reward.isWallet
                ? 'reward_wallet_after_payment'.tr()
                : 'reward_valid_days'.tr(args: ['${reward.validityDays}']),
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.black54),
          ),
          if (reward.canKeep && reward.canGift) ...[
            const SizedBox(height: 12),
            Text(
              'reward_choose'.tr(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _Option(
                    icon: Iconsax.wallet_check,
                    label: 'reward_keep'.tr(),
                    selected: !gift,
                    onTap: widget.enabled ? () => _setChoice('keep') : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Option(
                    icon: Iconsax.gift,
                    label: 'reward_gift'.tr(),
                    selected: gift,
                    onTap: widget.enabled ? () => _setChoice('gift') : null,
                  ),
                ),
              ],
            ),
          ],
          if (gift) ...[
            const SizedBox(height: 12),
            if (reward.giftNewUsersOnly)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'reward_new_users_only'.tr(),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            _field(_name, 'reward_gift_name'.tr(), Iconsax.user, maxLength: 60),
            const SizedBox(height: 8),
            _field(
              _phone,
              'reward_gift_phone'.tr(),
              Iconsax.call,
              keyboard: TextInputType.phone,
              hint: '01xxxxxxxxx',
              error:
                  phoneTyped &&
                      !SaudiPhoneUtils.isValidSaudiMobile(
                        SaudiPhoneUtils.toE164(_phone.text),
                      )
                  ? 'gift_recipient_phone_invalid'.tr()
                  : reward.giftPhoneIsNew == false
                  ? 'reward_phone_registered'.tr()
                  : null,
              onChanged: _phoneChanged,
            ),
            const SizedBox(height: 8),
            _field(
              _message,
              'reward_gift_message'.tr(),
              Iconsax.message,
              maxLength: 200,
              maxLines: 2,
            ),
            if (!_giftReady)
              Text(
                reward.canKeep
                    ? 'reward_gift_incomplete'.tr()
                    : reward.giftNewUsersOnly
                    ? 'reward_gift_required_new'.tr()
                    : 'reward_gift_required'.tr(),
                style: const TextStyle(color: Colors.orange, fontSize: 12),
              ),
          ],
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    String? hint,
    String? error,
    int? maxLength,
    int maxLines = 1,
    VoidCallback? onChanged,
  }) {
    return TextField(
      controller: controller,
      enabled: widget.enabled,
      keyboardType: keyboard,
      maxLength: maxLength,
      maxLines: maxLines,
      onChanged: (_) {
        setState(_sync);
        onChanged?.call();
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: error,
        counterText: '',
        isDense: true,
        prefixIcon: Icon(icon, size: 18),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _violet : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _violet),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? Colors.white : _violet, size: 20),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : _violet,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A live rule as a branch or product page shows it (`GET /rewards/offers`).
class RewardRuleInfo {
  const RewardRuleInfo({required this.description, required this.giftable});

  final String description;
  final bool giftable;
}

/// Lists the "buy X, get Y" rules for a branch or product; hidden when none.
class RewardRulesBanner extends StatefulWidget {
  const RewardRulesBanner({
    super.key,
    this.branchId,
    this.productType,
    this.productId,
    this.padding = EdgeInsets.zero,
  });

  final String? branchId;
  final String? productType;
  final String? productId;
  final EdgeInsetsGeometry padding;

  @override
  State<RewardRulesBanner> createState() => _RewardRulesBannerState();
}

class _RewardRulesBannerState extends State<RewardRulesBanner> {
  static const _ttl = Duration(minutes: 5);
  static final Map<String, (DateTime, Future<List<RewardRuleInfo>>)> _cache =
      {};

  late Future<List<RewardRuleInfo>> _future;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<List<RewardRuleInfo>> _fetch() {
    final query = <String, dynamic>{
      if (widget.branchId != null && widget.branchId!.isNotEmpty)
        'branchId': widget.branchId,
      if (widget.productType != null) 'productType': widget.productType,
      if (widget.productId != null && widget.productId!.isNotEmpty)
        'productId': widget.productId,
    };
    final key = query.toString();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.$1) < _ttl) return hit.$2;
    final future = DioClient.instance
        .get('${ApiConstants.baseUrl}/rewards/offers', queryParameters: query)
        .then((res) {
          final d = res.data;
          return asJsonList(d is Map ? d['data'] : d)
              .map(
                (r) => RewardRuleInfo(
                  description: r['description']?.toString() ?? '',
                  giftable: r['beneficiary'] != 'self',
                ),
              )
              .where((r) => r.description.isNotEmpty)
              .toList();
        })
        .catchError((_) {
          _cache.remove(key);
          return <RewardRuleInfo>[];
        });
    _cache[key] = (DateTime.now(), future);
    return future;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<RewardRuleInfo>>(
      future: _future,
      builder: (context, snap) {
        final rules = snap.data ?? const [];
        if (rules.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: widget.padding,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _violet.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _violet.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in rules)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Iconsax.gift, color: _violet, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.giftable
                                ? '${r.description} • ${'reward_giftable'.tr()}'
                                : r.description,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
