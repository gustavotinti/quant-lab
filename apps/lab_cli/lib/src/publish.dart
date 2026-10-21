import 'package:quant_core/quant_core.dart';
import 'package:quant_engine/quant_engine.dart';
import 'package:quant_market_data/quant_market_data.dart';
import 'package:quant_stats/quant_stats.dart' as st;

import 'etoro.dart';
import 'lab.dart';

/// Monta o JSON consumido pelo dashboard web (public/data/dashboard.json).
/// JSON não aceita NaN/Infinity — tudo passa por [_n].
Object? _n(double? v) =>
    v == null || !v.isFinite ? null : double.parse(v.toStringAsFixed(6));

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

/// Oportunidades + carteiras dimensionadas pelo DOMÍNIO (PortfolioSizer,
/// fonte única da política de alocação). Os clientes (web/app) apenas
/// multiplicam peso × capital e exibem — zero regra de negócio neles.
Map<String, Object?> _horizonteOpsECarteiras(
  List<Map<String, Object?>> ops,
  Map<String, Map<String, double>> correlacoes,
) {
  const sizer = PortfolioSizer();

  CandidatoOrdem? cand(Map<String, Object?> o) {
    final rec = (o['recomendacao'] as Map).cast<String, Object?>();
    final acao = rec['acao'];
    if (acao != 'comprar' && acao != 'vender') return null;
    return CandidatoOrdem(
      id: o['id'] as String,
      categoria: o['categoria'] as String? ?? '',
      assertividade: (rec['assertividade'] as num?)?.toDouble() ?? 0,
      stopEstimado: (rec['stopEstimado'] as num?)?.toDouble() ?? 0.05,
      alavancagemRecomendada:
          (rec['alavancagemRecomendada'] as num?)?.toInt() ?? 1,
      retornoEsperado: (rec['retornoEsperado'] as num?)?.toDouble() ?? -9,
      compra: acao == 'comprar',
    );
  }

  final todosCands = <CandidatoOrdem>[
    for (final o in ops)
      if (cand(o) case final c?) c,
  ];
  final etoroIds = <Object?>{
    for (final o in ops)
      if ((o['etoro'] as Map?)?['ticker'] != null) o['id'],
  };
  final etoroCands =
      [for (final c in todosCands) if (etoroIds.contains(c.id)) c];
  // sinal presente mas segurado na origem (abaixo do corte base de 55%)
  final seguradosBase = <String>[
    for (final o in ops)
      if ((o['recomendacao'] as Map)['acao'] == 'ficarDeFora' &&
          o['direcao'] != 'neutro')
        o['id'] as String,
  ];

  Map<String, Object?> uma(List<CandidatoOrdem> cands, PerfilRisco p,
      {required bool soEtoro}) {
    final cart = sizer.dimensionar(cands, p, correlacoes: correlacoes);
    final emitidas = {for (final o in cart.ordens) o.id};
    return {
      'cortePct': (p.corteAssertividade * 100).round(),
      'caixaPct': _n(cart.caixaPct),
      'ordens': [
        for (final o in cart.ordens)
          {'id': o.id, 'peso': _n(o.peso), 'alavancagem': o.alavancagem},
      ],
      'segurados': [
        ...seguradosBase,
        for (final c in cands)
          if (!emitidas.contains(c.id)) c.id,
      ],
      'foraEtoro': soEtoro
          ? [
              for (final c in todosCands)
                if (!etoroIds.contains(c.id) &&
                    c.assertividade >= p.corteAssertividade)
                  c.id,
            ]
          : const <String>[],
    };
  }

  return {
    'oportunidades': ops,
    'carteiras': {
      for (final p in PerfilRisco.todos)
        p.nome: {
          'etoro': uma(etoroCands, p, soEtoro: true),
          'todos': uma(todosCands, p, soEtoro: false),
        },
    },
  };
}

/// Placar do sistema (Motor de Track Record) → JSON público. Mede o
/// desempenho REAL das recomendações emitidas ao vivo; sem PII, vai direto no
/// dashboard.json para web/app só exibirem.
Map<String, Object?> placarJson(Placar p) {
  const labels = {
    'curto': 'Curto prazo',
    'medio': 'Médio prazo',
    'longo': 'Longo prazo',
  };
  String? iso(DateTime? d) => d == null ? null : _iso(d);
  return {
    'desde': iso(p.desde),
    'totalSinais': p.totalSinais,
    'totalFechados': p.totalFechados,
    'porHorizonte': {
      for (final e in p.porHorizonte.entries)
        e.key: () {
          final h = e.value;
          // equity pode crescer com o tempo; o sparkline usa a cauda.
          final eq = h.equity.length > 120
              ? h.equity.sublist(h.equity.length - 120)
              : h.equity;
          return {
            'label': labels[e.key] ?? e.key,
            'nFechados': h.nFechados,
            'nAbertos': h.nAbertos,
            'hitRate': _n(h.hitRate),
            'retornoMedio': _n(h.retornoMedioDirecional),
            'assertividadePrevista': _n(h.assertividadePrevistaMedia),
            'retornoAcum': _n(h.retornoAcum),
            'retornoAcumAlav': _n(h.retornoAcumAlav),
            'equity': [for (final v in eq) _n(v)],
            'plAberto': _n(h.plAbertoMedio),
          };
        }(),
    },
    'calibracao': [
      for (final f in p.calibracao)
        {
          'de': _n(f.de),
          'ate': _n(f.ate),
          'n': f.n,
          'real': _n(f.hitRateReal),
          'previsto': _n(f.previstoMedio),
        },
    ],
  };
}

/// Gatilho de saída/manutenção da posição — o "quando" da recomendação.
String _gatilho(StrategyKind? kind, bool compra) => switch (kind) {
      StrategyKind.tendencia => compra
          ? 'manter enquanto fechar acima da SMA-200; sair no fechamento abaixo'
          : 'manter enquanto fechar abaixo da SMA-200; recomprar no fechamento acima',
      StrategyKind.momentum => compra
          ? 'manter enquanto o momentum 12-1 for positivo; reavaliar a cada atualização'
          : 'manter enquanto o momentum 12-1 for negativo; reavaliar a cada atualização',
      StrategyKind.reversao =>
        'alvo: volta à média de 60 pregões (z = 0); reavaliar se esticar mais 1σ contra a posição',
      null => 'reavaliar a cada atualização diária dos dados',
    };

Map<String, Object?> dashboardJson(
    Lab lab, LabContext ctx, List<Hypothesis> hs) {
  final cenarios = ctx.cenarios;

  Map<String, Object?> cenStats(ScenarioStats s, String direcao) => {
        'n': s.n,
        'mediana': _n(s.mediana),
        'q1': _n(s.q1),
        'q3': _n(s.q3),
        'pior': _n(s.pior),
        'melhor': _n(s.melhor),
        'pctPositivo': _n(s.pctPositivo),
        // eficácia NA DIREÇÃO apontada: numa VENDA, cenário favorável é o
        // que caiu depois
        'pctFavoravel': _n(direcao == 'venda'
            ? (s.pctPositivo.isNaN ? double.nan : 1 - s.pctPositivo)
            : s.pctPositivo),
      };

  // ~3 anos amostrados a cada 5 pregões (preço + SMA-200 + datas) para o
  // gráfico do modal; o sparkline do card usa a cauda do mesmo vetor.
  Map<String, Object?>? chartData(String id) {
    final serie = ctx.series[id];
    if (serie == null || serie.length < 60) return null;
    final v = serie.values;
    final d = serie.dates;
    final smaFull = st.sma(v, 200);
    final idx = <int>[];
    for (var i = v.length - 1; i >= 0 && idx.length < 156; i -= 5) {
      idx.add(i);
    }
    final ordem = idx.reversed.toList();
    return {
      'd': [for (final i in ordem) _iso(d[i])],
      'v': [for (final i in ordem) _n(v[i])],
      's': [for (final i in ordem) _n(smaFull[i] ?? double.nan)],
    };
  }

  final charts = <String, Map<String, Object?>?>{
    for (final id in ctx.sinais.keys) id: chartData(id),
  };

  // 📡 radar de picos por ativo (independe do horizonte)
  final radares = <String, RadarPico?>{
    for (final id in ctx.sinais.keys)
      id: ctx.series[id] == null ? null : radarPico(ctx.series[id]!),
  };
  Map<String, Object?>? radarJson(RadarPico? r) => r == null
      ? null
      : {
          'tipo': r.tipo,
          'prob': _n(r.prob),
          'n': r.n,
          'medianaFwd21': _n(r.medianaFwd21),
          'leituras': r.leituras,
        };

  Map<String, Object?> oportunidadeJson(Oportunidade o, Horizon h) {
    final bt = ctx.backtests[o.indicator.id]?.porHorizonte(h);
    final cen = cenarios[o.indicator.id];
    final s = o.sinais;

    // ── recomendação acionável (assertividade + política de emissão) ────
    final compra = o.direcao == DirecaoOportunidade.compra;
    final venda = o.direcao == DirecaoOportunidade.venda;
    double? wr;
    var nT = 0;
    if (bt != null && (compra || venda)) {
      final dirSign = compra ? 1 : -1;
      final wd = bt.winRateDirecional(dirSign);
      if (!wd.isNaN) {
        wr = wd;
        nT = bt.nTradesDirecional(dirSign);
      } else if (!bt.winRate.isNaN) {
        wr = bt.winRate;
        nT = bt.nTrades;
      }
    }
    final stx =
        h == Horizon.curto ? cen?.fwd3m : (cen?.fwd12m ?? cen?.fwd3m);
    double? fav;
    var nA = 0;
    if ((compra || venda) && stx != null && !stx.pctPositivo.isNaN) {
      fav = venda ? 1 - stx.pctPositivo : stx.pctPositivo;
      nA = stx.n;
    }
    var ass = (compra || venda)
        ? assertividadeCombinada(
            winRate: wr, nTrades: nT, favoravel: fav, nAnalogos: nA)
        : null;
    var acao =
        decidirAcao(compra: compra, venda: venda, assertividade: ass);

    // 📡 RADAR COMO EMISSOR (só no curto — a janela dele é ~21 pregões):
    // quando as estratégias clássicas ficam de fora mas o estado técnico
    // esticado tem probabilidade empírica de virada que passa no MESMO
    // corte (com Laplace), a ordem nasce do radar. Sem backtest OOS →
    // alavancagem SEMPRE X1; a assertividade carrega o n dos análogos.
    EmissaoRadar? emiRadar;
    if (h == Horizon.curto &&
        (acao == Acao.ficarDeFora || acao == Acao.observar)) {
      final r = radares[o.indicator.id];
      if (r != null) {
        emiRadar = emissaoDoRadar(
            tipo: r.tipo,
            prob: r.prob,
            n: r.n,
            medianaFwd21: r.medianaFwd21);
      }
    }
    if (emiRadar != null) {
      acao = emiRadar.compra ? Acao.comprar : Acao.vender;
      ass = emiRadar.assertividade;
    }
    final compraEf = emiRadar?.compra ?? compra;
    final vendaEf = emiRadar == null ? venda : !emiRadar.compra;

    // Retorno esperado NA DIREÇÃO: mediana dos cenários análogos na janela
    // do horizonte (o que liga o sinal a dinheiro, não só a acerto). Para
    // ordens do radar, a mediana dos 21 pregões seguintes dos análogos.
    double? retornoEsperado;
    if (emiRadar != null) {
      retornoEsperado = emiRadar.retornoEsperado;
    } else if ((compra || venda) && stx != null && !stx.mediana.isNaN) {
      retornoEsperado = venda ? -stx.mediana : stx.mediana;
    }

    // Distância estimada até a invalidação do sinal (stop técnico):
    // tendência/momentum → distância à SMA-200; reversão e ordens do
    // radar → 1σ de 60 pregões.
    double? stopEstimado;
    if (compraEf || vendaEf) {
      final serieAtivo = ctx.series[o.indicator.id];
      double? sigma60;
      if (serieAtivo != null && serieAtivo.length >= 60 &&
          s.lastPrice != 0) {
        final sd = st.rollingStdLast(serieAtivo.values, 60);
        if (sd != null) sigma60 = sd / s.lastPrice.abs();
      }
      final kind = bt?.kind;
      if (emiRadar == null &&
          (kind == StrategyKind.tendencia || kind == StrategyKind.momentum) &&
          s.distSma200 != null) {
        stopEstimado = s.distSma200!.abs();
      } else {
        stopEstimado = sigma60;
      }
      stopEstimado = stopEstimado?.clamp(0.02, 0.25) ?? 0.05;
    }
    final et = etoroPorIndicador[o.indicator.id];
    final g = emiRadar != null
        ? 'sinal do radar: virada esperada em ~21 pregões; sair na virada, '
            'no stop ou se ela não vier em ~1 mês'
        : _gatilho(bt?.kind, compraEf);
    final alvo = et?.ticker ?? o.indicator.nome;
    final radarTag = emiRadar == null ? '' : ' [origem: Radar de Picos]';
    final texto = switch (acao) {
      Acao.comprar => 'COMPRAR $alvo — $g$radarTag',
      Acao.vender => 'VENDER (short) $alvo — $g$radarTag',
      Acao.observar =>
        'OBSERVAR ${o.indicator.nome} — sem base histórica suficiente '
            'para medir assertividade',
      Acao.ficarDeFora => compra || venda
          ? 'FICAR DE FORA de ${o.indicator.nome} — sinal presente, mas '
              'assertividade histórica abaixo de 55%'
          : 'FICAR DE FORA de ${o.indicator.nome} — sem sinal',
    };

    // Alavancagem PREDITIVA em degraus do eToro (X1/X2/X5): só sobe do X1
    // quando a evidência autoriza — meio-Kelly folgado E robustez fora da
    // amostra E assertividade alta. Prever não é chutar: é condicionar.
    // Como o risco por trade é fixado pelo stop, alavancar não aumenta a
    // perda planejada — aumenta a eficiência do capital. O degrau só sobe
    // quando o edge (meio-Kelly) é forte, a robustez confirma e a vol é
    // contida (liquidação em X2 exige ~50% adverso >> qualquer stop nosso).
    var alavancagemRecomendada = 1;
    if (emiRadar == null && (compra || venda) && bt != null &&
        o.alavancagem != null && ass != null) {
      final kelly = o.alavancagem!.kellyMeio;
      final vol = s.vol1yAnn ?? 1.0;
      final robusto = bt.sobreviveuForaDaAmostra &&
          bt.segmentosPositivos >= 2 &&
          ass.valor >= 0.60 &&
          kelly >= 1.0 &&
          vol <= 0.30;
      final muitoRobusto = robusto &&
          bt.segmentosPositivos == 3 &&
          ass.valor >= 0.70 &&
          kelly >= 2.5 &&
          vol <= 0.20;
      alavancagemRecomendada = muitoRobusto ? 5 : (robusto ? 2 : 1);
    }

    final dirSign2 = compraEf ? 1 : -1;
    return {
      'recomendacao': {
        'acao': acao.name,
        'texto': texto,
        'gatilho': g,
        'origem': emiRadar != null ? 'radar' : null,
        'assertividade': _n(ass?.valor),
        'base': ass?.base,
        'retornoEsperado': _n(retornoEsperado),
        'janelaRetorno':
            emiRadar != null ? '1m' : (h == Horizon.curto ? '3m' : '12m'),
        'stopEstimado': _n(stopEstimado),
        'expectanciaTrade': bt == null || !(compra || venda)
            ? null
            : _n(bt.expectanciaDirecional(dirSign2)),
        'payoff': bt == null || !(compra || venda)
            ? null
            : _n(bt.payoffDirecional(dirSign2)),
        'alavancagemRecomendada': alavancagemRecomendada,
      },
      'radar': radarJson(radares[o.indicator.id]),
      'etoro': et == null
          ? null
          : {'ticker': et.ticker, 'nota': et.nota},
      'id': o.indicator.id,
      'nome': o.indicator.nome,
      'categoria': o.indicator.category.label,
      'unidade': o.indicator.unidade,
      'direcao': emiRadar != null
          ? (emiRadar.compra ? 'compra' : 'venda')
          : o.direcao.name,
      'score': emiRadar != null
          ? (radares[o.indicator.id]!.prob * 100).roundToDouble()
          : o.score,
      'preco': _n(s.lastPrice),
      'dataPreco': _iso(s.lastDate),
      'alavancagem': o.alavancagem == null
          ? null
          : {
              'sugerida': _n(o.alavancagem!.sugerida),
              'kellyMeio': _n(o.alavancagem!.kellyMeio),
              'tetoVol': _n(o.alavancagem!.tetoPorVolatilidade),
            },
      'evidencias': [for (final e in o.evidencias) e.texto],
      'estrategia': bt == null
          ? null
          : {
              'nome': bt.kind.label,
              'winRate': _n(bt.winRate),
              'trades': bt.nTrades,
              'cagr': _n(bt.estrategia.cagr),
              'cagrBuyHold': _n(bt.buyHold.cagr),
              'maxDd': _n(bt.estrategia.maxDd),
              'sharpeOos': _n(bt.estrategiaOos.sharpe),
              'walkForward': '${bt.segmentosPositivos}/3',
              'sobreviveuOos': bt.sobreviveuForaDaAmostra,
            },
      'sinais': {
        'ret1m': _n(s.ret1m),
        'ret3m': _n(s.ret3m),
        'ret12m': _n(s.ret12m),
        'mom12x1': _n(s.momentum12x1),
        'distSma200': _n(s.distSma200),
        'z60': _n(s.zScore60d),
        'vol1y': _n(s.vol1yAnn),
        'ddTopo': _n(s.ddDoTopo),
      },
      'cenarios': cen == null
          ? null
          : {
              'n': cen.nAnalogos,
              'desde': _iso(cen.datas.first),
              'fwd3m': cen.fwd3m == null
                  ? null
                  : cenStats(cen.fwd3m!, o.direcao.name),
              'fwd12m': cen.fwd12m == null
                  ? null
                  : cenStats(cen.fwd12m!, o.direcao.name),
            },
    };
  }

  // Correlação dos retornos (~90 pregões alinhados por data) entre os
  // ativos negociáveis — insumo da penalidade de diversificação do
  // PortfolioSizer (duas posições que se movem juntas ≈ uma posição só).
  final idsNeg = [
    for (final id in ctx.sinais.keys)
      if ((ctx.series[id]?.length ?? 0) >= 60) id,
  ];
  final correlacoes = <String, Map<String, double>>{};
  for (var i = 0; i < idsNeg.length; i++) {
    final a = ctx.series[idsNeg[i]]!.tail(95);
    for (var j = i + 1; j < idsNeg.length; j++) {
      final al = a.alignWith(ctx.series[idsNeg[j]]!.tail(95));
      if (al.length < 40) continue;
      final c = st.pearson(st.simpleReturns(al.a), st.simpleReturns(al.b));
      if (!c.isNaN) (correlacoes[idsNeg[i]] ??= {})[idsNeg[j]] = c;
    }
  }

  final m = ctx.macro;
  String nome(String id) => indicadorPorId(id)?.nome ?? id;
  DateTime? ultima;
  for (final s in ctx.series.values) {
    if (s.isEmpty) continue;
    if (ultima == null || s.last.date.isAfter(ultima)) ultima = s.last.date;
  }

  return {
    'geradoEm': DateTime.now().toUtc().toIso8601String(),
    'ultimaObservacao': ultima == null ? null : _iso(ultima),
    'nIndicadores': catalogoInicial.length,
    'nSeries': ctx.series.length,
    'macro': m == null
        ? null
        : {
            'selic': _n(m.selicAtual),
            'selicDirecao': m.selicDirecao.name,
            'ipca12m': _n(m.ipca12m),
            'ipca3mAnualizado': _n(m.ipca3mAnualizado),
            'inflacaoTendencia': m.inflacaoTendencia.name,
            'juroReal': _n(m.juroRealAa),
            'dolar': _n(m.dolarAtual),
            'us10y': _n(m.us10yAtual),
            'us10yDirecao': m.us10yDirecao?.name,
            'dxyForte': m.dxyAcimaSma200,
            'juroRealEua': _n(m.juroRealEuaAa),
            'curva2s10s': _n(m.curva2s10sPp),
          },
    'horizontes': {
      for (final h in Horizon.values)
        h.name: {
          'label': h.label,
          'janela': h.janela,
          ..._horizonteOpsECarteiras(
              [for (final o in lab.oportunidades(ctx, h)) oportunidadeJson(o, h)],
              correlacoes),
        },
    },
    // radar de picos ranqueado por probabilidade de virada
    'radarPicos': ([
      for (final ind in catalogoInicial)
        if (ind.negociavel && radares[ind.id] != null)
          {
            'id': ind.id,
            'nome': ind.nome,
            'ticker': etoroPorIndicador[ind.id]?.ticker,
            ...radarJson(radares[ind.id])!,
          },
    ]..sort((a, b) => ((b['prob'] as num?) ?? 0)
        .compareTo((a['prob'] as num?) ?? 0))),
    // um gráfico por ativo (não por horizonte — evita triplicar o payload)
    'charts': {
      for (final e in charts.entries)
        if (e.value != null) e.key: e.value,
    },
    'hipoteses': [
      for (final h in hs.take(12))
        {
          'causa': nome(h.causaId),
          'efeito': nome(h.efeitoId),
          'lagMeses': h.lagMeses,
          'rhoTreino': _n(h.rhoTreino),
          'rhoTeste': _n(h.rhoTeste),
          'status': h.status,
        },
    ],
  };
}
