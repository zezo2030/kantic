import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/core/widgets/reward_offer.dart';
import 'package:user_app/features/referrals/presentation/widgets/referral_goals.dart';
import 'package:user_app/features/rewards/my_rewards_page.dart';

void main() {
  test('keep is sent as keep', () {
    expect(
      rewardChoicePayload(choice: 'keep', name: 'سارة', phone: '01012345678'),
      {'choice': 'keep'},
    );
  });

  test('a complete gift carries the name, E.164 phone and message', () {
    expect(
      rewardChoicePayload(
        choice: 'gift',
        name: ' سارة ',
        phone: '010 1234 5678',
        message: ' مبروك ',
      ),
      {
        'choice': 'gift',
        'name': 'سارة',
        'phone': '+201012345678',
        'message': 'مبروك',
      },
    );
  });

  test('an incomplete gift falls back to keep', () {
    expect(
      rewardChoicePayload(choice: 'gift', name: '', phone: '01012345678'),
      {'choice': 'keep'},
    );
    expect(
      rewardChoicePayload(choice: 'gift', name: 'سارة', phone: '01312345678'),
      {'choice': 'keep'},
    );
  });

  test('wallet credit and new-user gifts are read from the preview', () {
    final wallet = RewardPreview.fromJson({
      'reward': {'rewardType': 'wallet_percentage', 'beneficiary': 'self'},
    })!;
    expect((wallet.isWallet, wallet.canGift), (true, false));
    final gift = RewardPreview.fromJson({
      'reward': {
        'rewardType': 'free',
        'beneficiary': 'gift',
        'giftNewUsersOnly': true,
        'giftPhoneIsNew': false,
      },
    })!;
    expect(gift.giftNewUsersOnly && gift.giftPhoneIsNew == false, isTrue);
    // A server without the new fields.
    final old = RewardPreview.fromJson({
      'reward': {'rewardType': 'free'},
    })!;
    expect((old.isWallet, old.giftNewUsersOnly), (false, false));
    expect(old.giftPhoneIsNew, isNull);
  });

  test('my rewards and goals accept numbers sent as text', () {
    expect(MyReward({'walletAmount': '15.50'}).walletAmount, 15.5);
    expect(MyReward({}).walletAmount, isNull);
    expect(ReferralGoal({'goal': 5, 'count': 2}).progress, 0.4);
    expect(ReferralGoal({'goal': 5, 'count': 9}).progress, 1);
  });
}
