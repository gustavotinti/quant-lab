import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/http_client_provider.dart';
import '../data/gemini_oracle_repository.dart';
import '../domain/oracle_repository.dart';

final oracleRepositoryProvider = Provider<OracleRepository>(
  (ref) => GeminiOracleRepository(
    client: ref.watch(httpClientProvider),
    apiKey: ref.watch(appConfigProvider).geminiApiKey,
  ),
);
