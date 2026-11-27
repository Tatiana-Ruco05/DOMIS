import 'package:flutter_test/flutter_test.dart';
import 'package:central_logistica_gv/services/api/dispute_service.dart';
import 'package:central_logistica_gv/services/api/http_client.dart';

void main() {
  test('disputaIdDe lee todos los formatos', () {
    expect(disputaIdDe({'disputaId': 5}), 5);
    expect(disputaIdDe({'disputeId': '6'}), '6');
    expect(disputaIdDe({'id': 7}), 7);
    expect(disputaIdDe({'_id': 8}), 8);
    expect(disputaIdDe({'disputa': {'id': 9}}), 9);
    expect(disputaIdDe({'disputa': {'_id': 10}}), 10);
    expect(disputaIdDe({'id': null, 'disputaId': 'null'}), isNull);
    expect(disputaIdDe(null), isNull);
  });

  test('submitVersion y getDispute con id nulo no hacen peticion', () async {
    for (final bad in [null, 'null', 'undefined', '', 0, '-1']) {
      expect(DisputeService.submitVersion(bad, 'x'), throwsA(isA<DisputaSinIdException>()));
      expect(DisputeService.getDispute(bad), throwsA(isA<ApiException>()));
    }
  });
}
