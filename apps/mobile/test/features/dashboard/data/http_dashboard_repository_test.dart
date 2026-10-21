import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quantlab_app/src/features/dashboard/data/http_dashboard_repository.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_failure.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';

import '../../../helpers/fixtures.dart';

final _uri = Uri.parse('https://example.test/data/dashboard.json');

HttpDashboardRepository _repo(MockClientHandler handler) =>
    HttpDashboardRepository(client: MockClient(handler), uri: _uri);

void main() {
  test('parses the published dashboard', () async {
    final repo = _repo((request) async {
      expect(request.url, _uri);
      return http.Response.bytes(utf8.encode(readDashboardFixture()), 200);
    });

    final snapshot = await repo.fetchDashboard();

    expect(snapshot.horizons.keys, containsAll(Horizon.values));
    expect(snapshot.radar, isNotEmpty);
  });

  test('decodes UTF-8 even when the server omits the charset', () async {
    final repo = _repo(
      (_) async => http.Response.bytes(
        utf8.encode(
          json.encode({
            'horizontes': {
              'curto': {'label': 'Câmbio à vista'},
            },
          }),
        ),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );

    final snapshot = await repo.fetchDashboard();

    expect(snapshot.horizonLabel(Horizon.short), 'Câmbio à vista');
  });

  test('maps a non-200 status to DashboardHttpFailure', () async {
    final repo = _repo((_) async => http.Response('nope', 503));

    await expectLater(
      repo.fetchDashboard(),
      throwsA(
        isA<DashboardHttpFailure>().having((f) => f.statusCode, 'status', 503),
      ),
    );
  });

  test('maps invalid JSON to DashboardFormatFailure', () async {
    final repo = _repo((_) async => http.Response('{not json', 200));

    await expectLater(
      repo.fetchDashboard(),
      throwsA(isA<DashboardFormatFailure>()),
    );
  });

  test('maps a contract mismatch to DashboardFormatFailure', () async {
    final repo = _repo(
      (_) async => http.Response(json.encode({'radarPicos': 'oops'}), 200),
    );

    await expectLater(
      repo.fetchDashboard(),
      throwsA(isA<DashboardFormatFailure>()),
    );
  });

  test('maps a transport error to DashboardNetworkFailure', () async {
    final repo = _repo((_) async => throw http.ClientException('offline'));

    await expectLater(
      repo.fetchDashboard(),
      throwsA(isA<DashboardNetworkFailure>()),
    );
  });
}
