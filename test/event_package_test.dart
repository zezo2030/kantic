import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/features/events/data/models/event_request_model.dart';
import 'package:user_app/features/events/domain/entities/event_package.dart';

void main() {
  final config = <String, dynamic>{
    'packages': [
      {
        'id': 'a',
        'name': 'A',
        'eventType': 'all',
        'basePrice': 500,
        'includedPersons': 10,
        'pricePerPerson': 10,
        'maxPersons': 20,
        'items': ['ضيافة'],
      },
      {'id': 'b', 'name': 'B', 'eventType': 'birthday', 'basePrice': 700},
    ],
  };

  test('packages are offered by event type', () {
    expect(EventPackage.listFrom(config, 'birthday').map((p) => p.id), [
      'a',
      'b',
    ]);
    expect(EventPackage.listFrom(config, 'family').single.items, ['ضيافة']);
    expect(EventPackage.listFrom(config, null), isEmpty);
    expect(EventPackage.listFrom(const {}, 'family'), isEmpty);
  });

  test('a booking reads its package and invitation, or neither', () {
    final json = <String, dynamic>{
      'id': '1',
      'requesterId': 'u',
      'type': 'birthday',
      'branchId': 'b',
      'status': 'confirmed',
    };
    final plain = EventRequestModel.fromJson(json);
    expect(plain.packageName, isNull);
    expect(plain.packageItems, isEmpty);
    final full = EventRequestModel.fromJson({
      ...json,
      'packageSnapshot': {
        'name': 'A',
        'items': ['تزيين'],
      },
      'invitation': {'hostName': 'سارة', 'message': null},
    });
    expect(full.packageName, 'A');
    expect(full.packageItems, ['تزيين']);
    expect(full.invitationHostName, 'سارة');
    expect(full.invitationMessage, isNull);
  });
}
