import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/core/utils/qr_scope.dart';
import 'package:user_app/features/trips/domain/usecases/create_trip_request_usecase.dart';
import 'package:user_app/features/trips/presentation/cubit/create_trip_request_cubit.dart';

class _NoUseCase implements CreateTripRequestUseCase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('QR scope: own branch, every branch, or named branches', () {
    expect(QrScope.fromJson({'qrBranchIds': null}), isNull);
    expect(
      QrScope.fromJson({
        'qrBranchIds': ['*'],
      })!.allBranches,
      isTrue,
    );
    final group = QrScope.fromJson({
      'qrBranchIds': ['b'],
      'qrBranches': [
        {'name_ar': 'أ', 'name_en': 'A'},
        {'name_ar': 'ب', 'name_en': 'B'},
      ],
    })!;
    expect(group.names(arabic: true), 'أ، ب');
    expect(group.names(arabic: false), 'A, B');
  });

  test('a trip below the private headcount needs consent', () {
    final cubit = CreateTripRequestCubit(
      createTripRequestUseCase: _NoUseCase(),
    )
      ..updateSelectedBranchId('b')
      ..updateSchoolName('school')
      ..updatePreferredTime('09:00-12:00')
      ..applyTripConfig({'minimumStudents': 35, 'exclusiveStudents': 100})
      ..updateStudentsCount(99);
    expect(cubit.isValidBasicInfo, isFalse);
    cubit.sharedHallAccepted = true;
    expect(cubit.isValidBasicInfo, isTrue);

    cubit
      ..sharedHallAccepted = false
      ..updateStudentsCount(100);
    expect(cubit.isValidBasicInfo, isTrue);

    // A server without the rule asks for nothing.
    cubit
      ..applyTripConfig({'minimumStudents': 35})
      ..updateStudentsCount(40);
    expect(cubit.isValidBasicInfo, isTrue);
  });
}
