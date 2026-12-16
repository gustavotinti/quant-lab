import 'package:quant_engine/quant_engine.dart';
import 'package:test/test.dart';

/// Velas de 6h a partir de (abertura, máxima, mínima, fechamento).
List<Vela> velas(List<(double, double, double, double)> x) => [
      for (var i = 0; i < x.length; i++)
        Vela(i * velaMs, x[i].$1, x[i].$2, x[i].$3, x[i].$4, 1),
    ];

const calma = (100.0, 101.0, 99.0, 100.0);

OperacaoSimulada op(List<Vela> v, {int dir = 1, bool fechada = true}) =>
    simularOperacao(
        velas: v, tSinal: 0, direcao: dir, atr: 5, ultimaFechada: fechada);

void main() {
  test('entra na abertura da 2ª vela depois do sinal, nunca antes', () {
    expect(op(velas([calma, calma])).estado, EstadoOperacao.aguardando);
    final o = op(velas([calma, calma, (103, 104, 102, 103)]));
    expect(o.estado, EstadoOperacao.aberta);
    expect(o.entrada, 103);
    expect(o.stop, 93);
    expect(o.alvo, 118);
  });

  test('stop e alvo na mesma vela contam como stop', () {
    final o = op(velas([calma, calma, (100, 120, 85, 110)]));
    expect(o.motivo, 'stop');
    expect(o.retorno, closeTo(-0.10 - custoIdaVolta - fundingPorVela, 1e-12));
  });

  test('abertura além do stop sai no preço pior', () {
    final o = op(velas([calma, calma, calma, (80, 82, 79, 81)]));
    expect(o.saida, 80);
  });

  test('venda é simétrica', () {
    final o = op(velas([calma, calma, (100, 101, 84, 86)]), dir: -1);
    expect(o.motivo, 'alvo');
    expect(o.saida, 85);
    expect(o.retorno, closeTo(0.15 - custoIdaVolta - fundingPorVela, 1e-12));
  });

  test('vela em formação não encerra a operação', () {
    final v = velas([calma, calma, (100, 101, 85, 90)]);
    expect(op(v, fechada: false).estado, EstadoOperacao.aberta);
    expect(op(v).estado, EstadoOperacao.fechada);
  });

  test('sai por tempo depois de 12 velas', () {
    final o = op(velas(List.filled(20, calma)));
    expect(o.motivo, 'tempo');
    expect(o.tSaida, 13 * velaMs);
  });

  test('sinal não muda quando chegam velas futuras', () {
    final v = velas([
      for (var i = 0; i < 400; i++)
        () {
          final c = 100 + 20 * ((i * 37 % 101) / 101) + i * 0.1;
          return (c, c + 2, c - 2, c + (i.isEven ? 1 : -1));
        }(),
    ]);
    final cheio = IndicadoresCripto(v);
    for (final i in [230, 300, 350]) {
      final parcial = IndicadoresCripto(v.sublist(0, i + 1));
      for (final r in RegraCripto.values) {
        expect(parcial.sinal(r, i), cheio.sinal(r, i));
      }
      expect(parcial.atr[i], closeTo(cheio.atr[i], 1e-12));
    }
  });

  test('100 ganhos na mesma semana não aprovam a regra', () {
    final p = PlacarCripto.de(
        [for (var i = 0; i < 100; i++) OperacaoFechada(i, 1, 0.02)]);
    expect(p.amostraOk, isFalse);
    expect(p.aprovada, isFalse);
  });

  test('lucro que depende de poucas operações não é robusto', () {
    final p = PlacarCripto.de([
      for (var i = 0; i < 120; i++)
        OperacaoFechada(i * 86400000, 1, i % 30 == 0 ? 0.9 : -0.01),
    ]);
    expect(p.lucroOk, isTrue);
    expect(p.robustoOk, isFalse);
    expect(p.aprovada, isFalse);
  });
}
