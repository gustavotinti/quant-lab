import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/json/json_object.dart';
import '../domain/dashboard_failure.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_snapshot.dart';

/// Reads `dashboard.json` over HTTP. Parsing happens here, at the boundary,
/// so widgets only ever see typed models or a [DashboardFailure].
class HttpDashboardRepository implements DashboardRepository {
  HttpDashboardRepository({
    required this._client,
    required this._uri,
    this._timeout = const Duration(seconds: 20),
  });

  final http.Client _client;
  final Uri _uri;
  final Duration _timeout;

  @override
  Future<DashboardSnapshot> fetchDashboard() async {
    final http.Response response;
    try {
      response = await _client
          .get(_uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
    } on TimeoutException catch (e) {
      throw DashboardNetworkFailure(e);
    } on http.ClientException catch (e) {
      throw DashboardNetworkFailure(e);
    }

    if (response.statusCode != 200) {
      throw DashboardHttpFailure(response.statusCode);
    }

    try {
      // Decode the bytes as UTF-8 explicitly: `response.body` falls back to
      // latin1 when the server omits the charset.
      final decoded = json.decode(utf8.decode(response.bodyBytes));
      return DashboardSnapshot.fromJson(decoded);
    } on FormatException catch (e) {
      throw DashboardFormatFailure(e.message);
    } on JsonContractException catch (e) {
      throw DashboardFormatFailure(e.toString());
    }
  }
}
