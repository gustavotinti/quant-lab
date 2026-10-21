import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quantlab_app/src/features/oracle/data/gemini_oracle_repository.dart';
import 'package:quantlab_app/src/features/oracle/domain/oracle_failure.dart';
import 'package:quantlab_app/src/features/oracle/domain/oracle_prompt.dart';

GeminiOracleRepository _repo(MockClientHandler handler) =>
    GeminiOracleRepository(client: MockClient(handler), apiKey: 'test-key');

http.Response _answer(String text) => http.Response(
  json.encode({
    'candidates': [
      {
        'content': {
          'parts': [
            {'text': text},
          ],
        },
      },
    ],
  }),
  200,
);

void main() {
  test('sends the key in a header, never in the URL', () async {
    late http.Request sent;
    final repo = _repo((request) async {
      sent = request;
      return _answer('1. Search DOT -> SELL');
    });

    await repo.executionPlan('prompt');

    expect(sent.headers['x-goog-api-key'], 'test-key');
    expect(sent.url.queryParameters, isNot(contains('key')));
    expect(sent.url.toString(), isNot(contains('test-key')));
    expect(sent.url.path, endsWith('gemini-2.5-flash:generateContent'));

    final body = json.decode(sent.body) as Map<String, Object?>;
    expect(json.encode(body['system_instruction']), contains('ORACLE'));
    expect(json.encode(body['contents']), contains('prompt'));
    expect(oracleSystemInstruction, contains('never invent prices'));
  });

  test('returns the concatenated, trimmed text', () async {
    final repo = _repo((_) async => _answer('  1. Search DOT -> SELL  '));
    expect(await repo.executionPlan('p'), '1. Search DOT -> SELL');
  });

  test('an empty answer is an OracleEmptyResponse', () async {
    final repo = _repo(
      (_) async => http.Response(json.encode({'candidates': <Object?>[]}), 200),
    );
    await expectLater(
      repo.executionPlan('p'),
      throwsA(isA<OracleEmptyResponse>()),
    );
  });

  test('a transport error is an OracleNetworkFailure', () async {
    final repo = _repo((_) async => throw http.ClientException('offline'));
    await expectLater(
      repo.executionPlan('p'),
      throwsA(isA<OracleNetworkFailure>()),
    );
  });

  group('HTTP errors map to human messages', () {
    Future<OracleHttpFailure> failureFor(int status) async {
      final repo = _repo(
        (_) async => http.Response(
          json.encode({
            'error': {'message': 'raw API text'},
          }),
          status,
        ),
      );
      try {
        await repo.executionPlan('p');
      } on OracleHttpFailure catch (e) {
        return e;
      }
      throw StateError('expected an OracleHttpFailure');
    }

    test('402 quota / billing', () async {
      expect((await failureFor(402)).message, contains('quota'));
    });

    test('403 forbidden key', () async {
      expect((await failureFor(403)).message, contains('authorized'));
    });

    test('429 rate limited', () async {
      expect((await failureFor(429)).message, contains('busy'));
    });

    test('5xx server trouble', () async {
      for (final status in [500, 503]) {
        expect((await failureFor(status)).message, contains('trouble'));
      }
    });

    test('keeps the raw API text for logs only', () async {
      final failure = await failureFor(429);
      expect(failure.detail, 'raw API text');
      expect(failure.message, isNot(contains('raw API text')));
    });
  });
}
