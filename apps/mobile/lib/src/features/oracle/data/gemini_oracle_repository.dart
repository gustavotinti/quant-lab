import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/json/json_object.dart';
import '../domain/oracle_failure.dart';
import '../domain/oracle_prompt.dart';
import '../domain/oracle_repository.dart';

/// Calls Gemini's REST API directly (Android only).
///
/// The key travels in the `x-goog-api-key` header, never in the URL, so it
/// does not end up in proxy or server logs.
class GeminiOracleRepository implements OracleRepository {
  GeminiOracleRepository({
    required this._client,
    required this._apiKey,
    this.model = 'gemini-2.5-flash',
    this._timeout = const Duration(seconds: 45),
  });

  final http.Client _client;
  final String _apiKey;
  final String model;
  final Duration _timeout;

  Uri get _endpoint => Uri.https(
    'generativelanguage.googleapis.com',
    '/v1beta/models/$model:generateContent',
  );

  @override
  Future<String> executionPlan(String prompt) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': _apiKey,
            },
            body: json.encode({
              'system_instruction': {
                'parts': [
                  {'text': oracleSystemInstruction},
                ],
              },
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
              'generationConfig': {
                'temperature': 0.3,
                'maxOutputTokens': 1600,
                'thinkingConfig': {'thinkingBudget': 0},
              },
            }),
          )
          .timeout(_timeout);
    } on TimeoutException catch (e) {
      throw OracleNetworkFailure(e);
    } on http.ClientException catch (e) {
      throw OracleNetworkFailure(e);
    }

    if (response.statusCode != 200) {
      throw OracleHttpFailure(
        response.statusCode,
        detail: _errorDetail(response.bodyBytes),
      );
    }
    return _extractText(response.bodyBytes);
  }

  static String _extractText(List<int> bodyBytes) {
    try {
      final body = JsonObject.from(json.decode(utf8.decode(bodyBytes)));
      final candidates = body.objects('candidates');
      if (candidates.isEmpty) throw const OracleEmptyResponse();
      final parts = candidates.first.object('content')?.objects('parts');
      final text = [
        for (final p in parts ?? const <JsonObject>[]) p.string('text') ?? '',
      ].join().trim();
      if (text.isEmpty) throw const OracleEmptyResponse();
      return text;
    } on FormatException {
      throw const OracleEmptyResponse();
    } on JsonContractException {
      throw const OracleEmptyResponse();
    }
  }

  static String? _errorDetail(List<int> bodyBytes) {
    try {
      final body = JsonObject.from(json.decode(utf8.decode(bodyBytes)));
      return body.object('error')?.string('message');
    } on FormatException {
      return null;
    } on JsonContractException {
      return null;
    }
  }
}
