import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:quant_engine/quant_engine.dart';

import 'firestore_rest.dart';

/// Monitor de cripto em simulação (camada de aplicação). Lê só dados
/// PÚBLICOS da Bitrue: sem conta, sem chave e sem enviar ordens.
///
/// Lista fixada antes de ver qualquer resultado.
const moedasCripto = [
  'BTC', 'ETH', 'XRP', 'SOL', 'BNB', 'DOGE', 'ADA', 'LTC', //
  'LINK', 'DOT', 'AVAX', 'BCH', 'TRX', 'ATOM', 'UNI', 'NEAR',
  'FIL', 'ETC', 'XLM', 'AAVE', 'ALGO', 'VET', 'ICP', 'SAND',
];

const _colecao = 'crypto_sim';
const _arquivoHistorico = 'apps/lab_cli/assets/crypto_baseline.json';

Future<Object?> _get(http.Client c, String url) async {
  for (var k = 0;; k++) {
    try {
      final r = await c
          .get(Uri.parse(url), headers: {'User-Agent': 'QuantLab/1.0'})
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) return json.decode(r.body);
      throw HttpException('HTTP ${r.statusCode}');
    } catch (_) {
      if (k >= 3) rethrow;
      await Future<void>.delayed(Duration(seconds: 2 << k));
    }
  }
}

double _num(Object? x) => x is num ? x.toDouble() : double.parse('$x');

Future<List<Vela>> _velasBitrue(http.Client c, String moeda) async {
  final j = await _get(
      c,
      'https://fapi.bitrue.com/fapi/v1/klines'
      '?contractName=E-$moeda-USDT&interval=6h&limit=300');
  if (j is! List) throw const FormatException('velas fora do formato');
  return [
    for (final m in j.cast<Map<String, Object?>>())
      Vela(m['idx']! as int, _num(m['open']), _num(m['high']), _num(m['low']),
          _num(m['close']), _num(m['vol'])),
  ]..sort((a, b) => a.t.compareTo(b.t));
}

String _iso(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

/// `lab crypto-sim`: registra sinais novos, atualiza os abertos e gera
/// public/data/crypto.json. Retorna false se não deu para publicar.
Future<bool> rodarMonitorCripto() async {
  final fs = await FirestoreRest.abrir();
  final c = http.Client();
  try {
    final velas = <String, List<Vela>>{};
    final funding = <String, double>{};
    final falhas = <String>[];
    for (final m in moedasCripto) {
      try {
        velas[m] = await _velasBitrue(c, m);
      } catch (e) {
        falhas.add(m);
        stdout.writeln('  $m: sem velas (${e.runtimeType})');
        continue;
      }
      try {
        final j = await _get(c,
            'https://fapi.bitrue.com/fapi/v1/index?contractName=E-$m-USDT');
        if (j is Map && j['currentFundRate'] != null) {
          funding[m] = _num(j['currentFundRate']);
        }
      } catch (_) {/* informativo: segue sem ele */}
    }
    if (velas.length < moedasCripto.length / 2) {
      stdout.writeln('Cripto: Bitrue respondeu ${velas.length} moedas; '
          'nada publicado.');
      return false;
    }

    final log = <String, Map<String, Object?>>{};
    if (fs != null) {
      for (final (id, campos) in await fs.listar(_colecao)) {
        if (campos['versao'] == versaoCripto) log[id] = campos;
      }
    } else {
      stdout.writeln('Cripto: sem cofre do Firestore; rodada só de leitura.');
    }

    final agora = DateTime.now().toUtc().millisecondsSinceEpoch;
    Future<void> salvar(String id, Map<String, Object?> campos) async {
      log[id] = campos;
      if (fs == null) return;
      final s = await fs.patch('$_colecao/$id', campos);
      if (s >= 300) throw HttpException('Firestore HTTP $s');
    }

    // 1) acompanha o que já está registrado
    for (final e in [...log.entries]) {
      final s = e.value;
      if (s['estado'] == 'fechada') continue;
      final v = velas[s['moeda']];
      if (v == null) continue;
      final tSinal = s['tSinal']! as int;
      // sem a vela de entrada no histórico não dá para medir: não inventa
      if (v.first.t > tEntradaDe(tSinal)) {
        stdout.writeln('  ${e.key}: fora da janela de velas, sem medição');
        continue;
      }
      final op = simularOperacao(
        velas: v,
        tSinal: tSinal,
        direcao: s['direcao']! as int,
        atr: _num(s['atr']),
        ultimaFechada: v.last.t + velaMs <= agora,
      );
      await salvar(e.key, {
        ...s,
        'estado': op.estado.name,
        'entrada': op.entrada,
        'stop': op.stop,
        'alvo': op.alvo,
        'saida': op.saida,
        'tSaida': op.tSaida,
        'motivo': op.motivo,
        'retorno': op.retorno,
        'piorContra': op.piorContra,
      });
    }

    // 2) lê o mercado e registra sinais da última vela FECHADA
    final leituras = <Map<String, Object?>>[];
    for (final MapEntry(key: m, value: v) in velas.entries) {
      final ind = IndicadoresCripto(v);
      final i = v.lastIndexWhere((x) => x.t + velaMs <= agora);
      if (i < IndicadoresCripto.aquecimento) continue;
      final recente = agora - v[i].t < 2 * velaMs;
      var volMedio = 0.0;
      for (var k = i - 40; k < i; k++) {
        volMedio += v[k].v / 40;
      }
      leituras.add({
        'moeda': m,
        'preco': v.last.c,
        'var24h': v.last.c / v[i - 3].c - 1,
        'tendencia': ind.ema50[i] > ind.ema200[i] && v[i].c > ind.ema200[i]
            ? 1
            : ind.ema50[i] < ind.ema200[i] && v[i].c < ind.ema200[i]
                ? -1
                : 0,
        'rsi': ind.rsi[i],
        'volume': volMedio == 0 ? null : v[i].v / volMedio,
        'atrPct': ind.atr[i] / v[i].c,
        'funding': funding[m],
      });
      if (!recente) continue;
      for (final r in RegraCripto.values) {
        final d = ind.sinal(r, i);
        if (d == 0) continue;
        final ocupada = log.values.any((s) =>
            s['moeda'] == m && s['regra'] == r.name && s['estado'] != 'fechada');
        final id = '${versaoCripto}_${v[i].t}_${r.name}_$m';
        if (ocupada || log.containsKey(id)) continue;
        await salvar(id, {
          'versao': versaoCripto,
          'moeda': m,
          'regra': r.name,
          'direcao': d,
          'tSinal': v[i].t,
          'tEntrada': tEntradaDe(v[i].t),
          'registradoEm': _iso(agora),
          'precoSinal': v[i].c,
          'atr': ind.atr[i],
          'estado': EstadoOperacao.aguardando.name,
        });
        stdout.writeln('  sinal: $m ${d > 0 ? "alta" : "baixa"} (${r.name})');
      }
    }

    // 3) placar e publicação
    final hist = File(_arquivoHistorico).existsSync()
        ? json.decode(File(_arquivoHistorico).readAsStringSync()) as Map
        : const <String, Object?>{};
    final sinais = log.entries
        .map((e) => <String, Object?>{'id': e.key, ...e.value}..remove('versao'))
        .toList()
      ..sort((a, b) => (b['tSinal']! as int).compareTo(a['tSinal']! as int));
    List<OperacaoFechada> fechadas(RegraCripto r) => [
          for (final s in sinais)
            if (s['regra'] == r.name && s['estado'] == 'fechada')
              OperacaoFechada(s['tSinal']! as int, s['direcao']! as int,
                  _num(s['retorno'])),
        ];
    final out = {
      'geradoEm': _iso(agora),
      'versao': versaoCripto,
      'simulacao': true,
      'moedas': moedasCripto.length,
      'falhas': falhas,
      'parametros': {
        'stopAtr': stopAtr,
        'alvoAtr': alvoAtr,
        'maxHoras': maxVelas * 6,
        'custoIdaVolta': custoIdaVolta,
        'nMin': PlacarCripto.nMin,
        'diasMin': PlacarCripto.diasMin,
      },
      'regras': [
        for (final r in RegraCripto.values)
          {
            'id': r.name,
            'nome': r.nome,
            'descricao': r.descricao,
            'historico': (hist['regras'] as Map?)?[r.name],
            'placar': PlacarCripto.de(fechadas(r)).toJson(),
          },
      ],
      'leituras': leituras,
      // abertos sempre; dos fechados, os 200 mais recentes
      'sinais': [
        ...sinais.where((s) => s['estado'] != 'fechada'),
        ...sinais.where((s) => s['estado'] == 'fechada').take(200),
      ],
    };
    File('public/data/crypto.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(json.encode(out));
    stdout.writeln('Cripto: ${leituras.length} moedas lidas, '
        '${sinais.length} sinais no registro.');
    return true;
  } finally {
    c.close();
    fs?.close();
  }
}

/// `lab crypto-backtest`: mede as MESMAS regras em velas de 6h da Binance
/// desde 2021 (a Bitrue só devolve 75 dias) e grava a referência histórica.
Future<void> rodarTesteHistoricoCripto() async {
  final c = http.Client();
  final corte = DateTime.utc(2024, 7).millisecondsSinceEpoch;
  final ops = {
    for (final r in RegraCripto.values) r: <OperacaoFechada>[],
  };
  var moedas = 0;
  try {
    for (final m in moedasCripto) {
      final v = <Vela>[];
      var t = DateTime.utc(2021).millisecondsSinceEpoch;
      while (true) {
        final j = await _get(
            c,
            'https://data-api.binance.vision/api/v3/klines'
            '?symbol=${m}USDT&interval=6h&limit=1000&startTime=$t') as List;
        for (final k in j.cast<List<Object?>>()) {
          v.add(Vela(k[0]! as int, _num(k[1]), _num(k[2]), _num(k[3]),
              _num(k[4]), _num(k[7])));
        }
        if (j.length < 1000) break;
        t = v.last.t + velaMs;
      }
      if (v.isEmpty) continue;
      v.removeLast(); // em formação
      moedas++;
      final ind = IndicadoresCripto(v);
      for (final r in RegraCripto.values) {
        ops[r]!.addAll(testarRegra(ind, r));
      }
    }
  } finally {
    c.close();
  }
  final regras = <String, Object?>{};
  for (final r in RegraCripto.values) {
    final a = PlacarCripto.de(ops[r]!.where((o) => o.tSinal < corte).toList());
    final b = PlacarCripto.de(ops[r]!.where((o) => o.tSinal >= corte).toList());
    regras[r.name] = {'ate2024': a.toJson(), 'desde2024': b.toJson()};
    for (final (n, p) in [('2021 a jun/24', a), ('jul/24 a hoje', b)]) {
      stdout.writeln('${r.name.padRight(11)} $n  n=${p.n} '
          'acerto ${(p.acerto! * 100).toStringAsFixed(1)}% '
          'media ${(p.media! * 100).toStringAsFixed(2)}% '
          't=${p.t?.toStringAsFixed(1)} aprovada=${p.aprovada}');
    }
  }
  File(_arquivoHistorico)
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
      'versao': versaoCripto,
      'fonte': 'Binance spot, velas de 6h, $moedas moedas, desde 2021',
      'geradoEm': DateTime.now().toUtc().toIso8601String(),
      'regras': regras,
    }));
}
