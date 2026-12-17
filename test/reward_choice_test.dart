import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/core/widgets/reward_offer.dart';

void main() {
  test('keep is sent as keep', () {
    expect(
      rewardChoicePayload(choice: 'keep', name: 'سارة', phone: '0501234567'),
      {'choice': 'keep'},
    );
  });

  test('a complete gift carries the name, E.164 phone and message', () {
    expect(
      rewardChoicePayload(
        choice: 'gift',
        name: ' سارة ',
        phone: '050 123 4567',
        message: ' مبروك ',
      ),
      {
        'choice': 'gift',
        'name': 'سارة',
        'phone': '+966501234567',
        'message': 'مبروك',
      },
    );
  });

  test('an incomplete gift falls back to keep', () {
    expect(
      rewardChoicePayload(choice: 'gift', name: '', phone: '0501234567'),
      {'choice': 'keep'},
    );
    expect(
      rewardChoicePayload(choice: 'gift', name: 'سارة', phone: '0401234567'),
      {'choice': 'keep'},
    );
  });
}
