import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/core/services/install_referrer_service.dart';

void main() {
  test('reads the campaign code from a Play referrer', () {
    const read = InstallReferrerService.campaignCode;
    expect(read('campaign_code=KNABC123'), 'KNABC123');
    expect(read('campaign_code%3DKNABC123'), isNull);
    expect(read('utm_source=google-play&utm_medium=organic'), isNull);
    expect(read('campaign_code=<script>'), isNull);
    expect(read('%'), isNull);
    expect(read(null), isNull);
  });
}
