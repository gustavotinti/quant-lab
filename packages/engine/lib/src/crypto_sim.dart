import 'dart:math' as math;

import 'package:quant_stats/quant_stats.dart' as st;

/// Monitor de cripto em SIMULAÇÃO (velas de 6h): regras, execução simulada
/// e critério de aprovação. Domínio puro — o mesmo código roda no teste
/// histórico e no monitor ao vivo, então os dois números são comparáveis.
///
/// Nada aqui envia ordens: o sistema lê, registra e mede.

/// Vela já fechada ou em formação. [t] é a ABERTURA (UTC, ms).
class Vela {
  const Vela(this.t, this.o, this.h, this.l, this.c, this.v);
  final int t;
  final double o, h, l, c, v;
}

const int velaMs = 6 * 3600 * 1000;

enum RegraCripto {
  rompimento('Rompimento de 20 dias',
      'Fecha além da máxima ou mínima dos últimos 20 dias.'),
  recuo('Recuo na tendência',
      'Recuo do RSI contra uma tendência ainda intacta (EMA 50 x 200).'),
  exaustao('Exaustão', 'RSI abaixo de 25 ou acima de 75: aposta na volta.');

  const RegraCripto(this.nome, this.descricao);
  final String nome, descricao;
}

/// Parâmetros fixados ANTES de olhar o resultado. Mudar qualquer um invalida
/// o placar: suba [versaoCripto] para começar um registro novo.
const String versaoCripto = 'v1';
const double stopAtr = 2, alvoAtr = 3;
const int maxVelas = 12; // 72h
const double custoIdaVolta = 0.0020; // taxas + derrapagem
const double fundingPorVela = 0.000075; // 0,01% a cada 8h, sempre como custo

/// Indicadores de uma moeda. Cada posição usa só dados até aquela vela.
class IndicadoresCripto {
  IndicadoresCripto(this.velas)
      : rsi = st.rsiSeries([for (final x in velas) x.c]),
        ema50 = _ema(velas, 50),
        ema200 = _ema(velas, 200),
        atr = _atr(velas);

  final List<Vela> velas;
  final List<double?> rsi;
  final List<double> ema50, ema200, atr;

  static const int aquecimento = 220;

  /// +1 compra, -1 venda, 0 nada — lido no FECHAMENTO da vela [i].
  int sinal(RegraCripto regra, int i) {
    if (i < aquecimento) return 0;
    final c = velas[i].c;
    final r = rsi[i] ?? 50;
    switch (regra) {
      case RegraCripto.rompimento:
        var topo = double.negativeInfinity, fundo = double.infinity;
        for (var k = i - 80; k < i; k++) {
          topo = math.max(topo, velas[k].h);
          fundo = math.min(fundo, velas[k].l);
        }
        return c > topo ? 1 : (c < fundo ? -1 : 0);
      case RegraCripto.recuo:
        if (ema50[i] > ema200[i] && r < 40 && c > ema200[i]) return 1;
        if (ema50[i] < ema200[i] && r > 60 && c < ema200[i]) return -1;
        return 0;
      case RegraCripto.exaustao:
        return r < 25 ? 1 : (r > 75 ? -1 : 0);
    }
  }

  static List<double> _ema(List<Vela> v, int n) {
    final k = 2 / (n + 1);
    final out = <double>[];
    for (final x in v) {
      out.add(out.isEmpty ? x.c : x.c * k + out.last * (1 - k));
    }
    return out;
  }

  static List<double> _atr(List<Vela> v, [int n = 14]) {
    final out = <double>[];
    for (var i = 0; i < v.length; i++) {
      final tr = i == 0
          ? v[i].h - v[i].l
          : math.max(v[i].h, v[i - 1].c) - math.min(v[i].l, v[i - 1].c);
      out.add(i == 0 ? tr : (out.last * (n - 1) + tr) / n);
    }
    return out;
  }
}

enum EstadoOperacao { aguardando, aberta, fechada }

class OperacaoSimulada {
  const OperacaoSimulada({
    required this.estado,
    this.entrada,
    this.stop,
    this.alvo,
    this.saida,
    this.tSaida,
    this.motivo,
    this.retorno,
    this.piorContra,
  });

  final EstadoOperacao estado;
  final double? entrada, stop, alvo, saida;

  /// Abertura da vela em que saiu (ms).
  final int? tSaida;
  final String? motivo; // stop | alvo | tempo

  /// Retorno líquido de custos e SEM alavancagem (marcado a mercado se aberta).
  final double? retorno;
  final double? piorContra;
}

/// Hora da entrada: o sinal nasce no fechamento da vela [tSinal]; o aviso sai
/// durante a vela seguinte; a entrada é na abertura da próxima. Assim todo
/// sinal fica registrado antes de existir preço de entrada.
int tEntradaDe(int tSinal) => tSinal + 2 * velaMs;

/// Executa a operação sobre [velas] (a última pode estar em formação se
/// [ultimaFechada] for false; vela em formação nunca encerra operação).
/// Stop e alvo na mesma vela contam como STOP.
OperacaoSimulada simularOperacao({
  required List<Vela> velas,
  required int tSinal,
  required int direcao,
  required double atr,
  bool ultimaFechada = true,
}) {
  final tEntrada = tEntradaDe(tSinal);
  final ini = velas.indexWhere((x) => x.t >= tEntrada);
  if (ini < 0) {
    return const OperacaoSimulada(estado: EstadoOperacao.aguardando);
  }
  final entrada = velas[ini].o;
  final stop = entrada - direcao * stopAtr * atr;
  final alvo = entrada + direcao * alvoAtr * atr;
  var pior = 0.0;

  double liquido(double preco, int n) =>
      direcao * (preco / entrada - 1) - custoIdaVolta - fundingPorVela * n;

  OperacaoSimulada fecha(double preco, int i, String motivo) =>
      OperacaoSimulada(
        estado: EstadoOperacao.fechada,
        entrada: entrada,
        stop: stop,
        alvo: alvo,
        saida: preco,
        tSaida: velas[i].t,
        motivo: motivo,
        retorno: liquido(preco, i - ini + 1),
        piorContra: pior,
      );

  for (var i = ini; i < velas.length; i++) {
    final x = velas[i];
    final contra = direcao > 0 ? x.l : x.h;
    final favor = direcao > 0 ? x.h : x.l;
    pior = math.min(pior, direcao * (contra / entrada - 1));
    if (i == velas.length - 1 && !ultimaFechada) break;
    if (direcao * (contra - stop) <= 0) {
      // abriu além do stop: sai no preço pior, o de abertura
      final pulou = direcao * (x.o - stop) < 0;
      return fecha(pulou ? x.o : stop, i, 'stop');
    }
    if (direcao * (favor - alvo) >= 0) return fecha(alvo, i, 'alvo');
    if (i - ini + 1 >= maxVelas) return fecha(x.c, i, 'tempo');
  }
  return OperacaoSimulada(
    estado: EstadoOperacao.aberta,
    entrada: entrada,
    stop: stop,
    alvo: alvo,
    retorno: liquido(velas.last.c, velas.length - ini),
    piorContra: pior,
  );
}

class OperacaoFechada {
  const OperacaoFechada(this.tSinal, this.direcao, this.retorno);
  final int tSinal, direcao;
  final double retorno;
}

/// Teste histórico de uma regra numa moeda: uma posição por vez.
List<OperacaoFechada> testarRegra(IndicadoresCripto ind, RegraCripto regra) {
  final out = <OperacaoFechada>[];
  final v = ind.velas;
  var i = IndicadoresCripto.aquecimento;
  while (i < v.length) {
    final d = ind.sinal(regra, i);
    if (d == 0) {
      i++;
      continue;
    }
    final fim = math.min(v.length, i + 2 + maxVelas + 1);
    final op = simularOperacao(
      velas: v.sublist(i, fim),
      tSinal: v[i].t,
      direcao: d,
      atr: ind.atr[i],
    );
    if (op.estado != EstadoOperacao.fechada) break;
    out.add(OperacaoFechada(v[i].t, d, op.retorno!));
    while (i < v.length && v[i].t < op.tSaida!) {
      i++;
    }
  }
  return out;
}

/// Placar com erro agrupado por semana: as moedas andam juntas, então 10
/// sinais na mesma semana valem bem menos que 10 evidências.
class PlacarCripto {
  const PlacarCripto({
    required this.n,
    required this.dias,
    required this.acerto,
    required this.media,
    required this.t,
    required this.semMelhores,
  });

  factory PlacarCripto.de(List<OperacaoFechada> ops) {
    if (ops.isEmpty) {
      return const PlacarCripto(
          n: 0, dias: 0, acerto: null, media: null, t: null, semMelhores: null);
    }
    final rs = [for (final o in ops) o.retorno];
    final m = rs.reduce((a, b) => a + b) / rs.length;
    final semanas = <int, double>{};
    var ini = ops.first.tSinal, fim = ini;
    for (final o in ops) {
      final k = o.tSinal ~/ (7 * 86400000);
      semanas[k] = (semanas[k] ?? 0) + o.retorno - m;
      ini = math.min(ini, o.tSinal);
      fim = math.max(fim, o.tSinal);
    }
    var soma2 = 0.0;
    for (final x in semanas.values) {
      soma2 += x * x;
    }
    final erro = math.sqrt(soma2) / rs.length;
    final ord = [...rs]..sort();
    final corte = math.max(1, (rs.length * 0.05).ceil());
    final resto = ord.sublist(0, ord.length - corte);
    return PlacarCripto(
      n: rs.length,
      dias: (fim - ini) ~/ 86400000,
      acerto: rs.where((r) => r > 0).length / rs.length,
      media: m,
      t: semanas.length < 4 || erro == 0 ? null : m / erro,
      semMelhores: resto.isEmpty ? null : resto.reduce((a, b) => a + b),
    );
  }

  final int n, dias;
  final double? acerto, media, t;

  /// Soma dos retornos sem os 5% melhores resultados.
  final double? semMelhores;

  static const int nMin = 100, diasMin = 60;

  /// Três regras testadas ao mesmo tempo: 2,4 equivale a ~5% no conjunto.
  static const double tMin = 2.4;

  bool get amostraOk => n >= nMin && dias >= diasMin;
  bool get lucroOk => (media ?? 0) > 0;
  bool get sorteOk => (t ?? 0) >= tMin;
  bool get robustoOk => (semMelhores ?? 0) > 0;
  bool get aprovada => amostraOk && lucroOk && sorteOk && robustoOk;

  Map<String, Object?> toJson() => {
        'n': n,
        'dias': dias,
        'acerto': acerto,
        'media': media,
        't': t,
        'amostraOk': amostraOk,
        'lucroOk': lucroOk,
        'sorteOk': sorteOk,
        'robustoOk': robustoOk,
        'aprovada': aprovada,
      };
}
