// Monitor de cripto (simulação): lê /data/crypto.json e avisa sinais novos.
(() => {
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
  const num = (v, d = 2) => v == null || !isFinite(v) ? '–'
    : v.toLocaleString('pt-BR', { minimumFractionDigits: d, maximumFractionDigits: d });
  const pct = (v, d = 1) => v == null ? '–' : `${v > 0 ? '+' : ''}${num(v * 100, d)}%`;
  const preco = (v) => v == null ? '–'
    : v.toLocaleString('pt-BR', { maximumSignificantDigits: v >= 1000 ? 7 : 5 });
  const hora = (t) => new Date(t).toLocaleString('pt-BR',
    { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  const cor = (v) => v > 0 ? 'alta' : v < 0 ? 'baixa' : '';
  const lado = (d) => d > 0 ? '<span class="alta">▲ Long</span>' : '<span class="baixa">▼ Short</span>';
  const ler = (k) => { try { return JSON.parse(localStorage.getItem(k)); } catch { return null; } };
  const guardar = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch { /* sem armazenamento */ } };

  let D = null;
  let avisados = new Set(ler('ql_cripto_avisados') || []);
  const nomeRegra = (id) => D.regras.find((r) => r.id === id)?.nome ?? id;

  function status() {
    const h = (Date.now() - Date.parse(D.geradoEm)) / 36e5;
    $('status').className = h > 8 ? 'alerta' : 'dim';
    $('status').textContent = h > 8
      ? `Leitura atrasada: a última foi em ${hora(D.geradoEm)}. Não use estes sinais até ela atualizar.`
      : `Última leitura: ${hora(D.geradoEm)}. ${D.leituras.length} de ${D.moedas} moedas, velas de 6 horas.`;
  }

  function novos() {
    const n = D.sinais.filter((s) => s.estado !== 'fechada' && !avisados.has(s.id));
    $('novos').hidden = !n.length;
    document.title = `${n.length ? `(${n.length}) ` : ''}Monitor de cripto · QuantLab`;
    if (!n.length) return n;
    $('novos').innerHTML = `<h2>${n.length === 1 ? '1 sinal novo' : `${n.length} sinais novos`}</h2>
      <p>${n.map((s) => `${esc(s.moeda)} ${s.direcao > 0 ? 'long' : 'short'}`).join(', ')}</p>
      <p><button type="button" class="sec" id="visto">Marcar como visto</button></p>`;
    $('visto').onclick = () => {
      n.forEach((s) => avisados.add(s.id));
      guardar('ql_cripto_avisados', [...avisados].slice(-500));
      novos();
    };
    return n;
  }

  function ativos() {
    const a = D.sinais.filter((s) => s.estado !== 'fechada');
    $('ativos').innerHTML = a.length ? a.map((s) => {
      const esp = s.estado === 'aguardando';
      const e = esp ? s.precoSinal : s.entrada;
      const st = esp ? e - s.direcao * D.parametros.stopAtr * s.atr : s.stop;
      const al = esp ? e + s.direcao * D.parametros.alvoAtr * s.atr : s.alvo;
      return `<article class="painel">
        <div class="linha"><h3>${esc(s.moeda)}USDT</h3>${lado(s.direcao)}</div>
        <div class="dim peq">${esc(nomeRegra(s.regra))}</div>
        <dl><dt>${esp ? 'Entra em' : 'Entrou em'}</dt><dd>${hora(s.tEntrada)}</dd>
          <dt>${esp ? 'Entrada estimada' : 'Entrada'}</dt><dd>${preco(e)}</dd>
          <dt>Stop${esp ? ' estimado' : ''}</dt><dd>${preco(st)} (${pct(st / e - 1)})</dd>
          <dt>Alvo${esp ? ' estimado' : ''}</dt><dd>${preco(al)} (${pct(al / e - 1)})</dd>
          ${esp ? '' : `<dt>Resultado agora</dt><dd class="${cor(s.retorno)}">${pct(s.retorno, 2)}</dd>`}</dl>
        <button type="button" class="sec" data-usar='${esc(JSON.stringify({ d: s.direcao, e, st }))}'>Usar na calculadora</button>
      </article>`;
    }).join('') : '<p class="dim">Nenhum sinal agora. O monitor continua lendo e avisa aqui quando aparecer.</p>';
  }

  function regras() {
    const ok = D.regras.filter((r) => r.placar.aprovada);
    $('veredito').hidden = false;
    $('veredito').innerHTML = ok.length
      ? `<b>Aprovada na simulação: ${ok.map((r) => esc(r.nome)).join(', ')}.</b><p class="dim">Resultado passado não garante os próximos.</p>`
      : '<b>Nenhuma regra foi aprovada até agora.</b><p class="dim">No teste com dados desde 2021, as três ficaram dentro do que a sorte explica ou perderam. Acompanhe os sinais sem colocar dinheiro.</p>';
    $('regras').innerHTML = D.regras.map((r) => {
      const p = r.placar, h = r.historico?.desde2024;
      const item = (b, t) => `<li>${p.n && b ? '<span class="alta">✓</span>' : '<span class="dim">○</span>'} ${t}</li>`;
      return `<article class="painel"><h3>${esc(r.nome)}</h3><div class="dim peq">${esc(r.descricao)}</div>
        <dl><dt>Sinais encerrados</dt><dd>${p.n} de ${D.parametros.nMin}</dd>
          <dt>Dias de registro</dt><dd>${p.dias} de ${D.parametros.diasMin}</dd>
          <dt>Acerto na simulação</dt><dd>${p.acerto == null ? '–' : num(p.acerto * 100, 0) + '%'}</dd>
          <dt>Média por operação</dt><dd class="${cor(p.media)}">${pct(p.media, 2)}</dd>
          ${h ? `<dt>Histórico desde jul/24</dt><dd>${num(h.acerto * 100, 0)}%, média ${pct(h.media, 2)}</dd>` : ''}</dl>
        <ul class="peq">${item(p.amostraOk, 'Amostra suficiente')}${item(p.lucroOk, 'Lucro após custos')}${item(p.sorteOk, 'Melhor que sorte')}${item(p.robustoOk, 'Não depende de poucas operações')}</ul>
      </article>`;
    }).join('');
  }

  function tabelas() {
    $('leituras').innerHTML = `<thead><tr><th>Moeda</th><th>Preço</th><th>24h</th><th>Tendência</th><th>RSI</th><th>Volume</th><th>Oscilação 6h</th><th>Financiamento</th></tr></thead><tbody>${
      D.leituras.map((l) => `<tr><td>${esc(l.moeda)}</td><td>${preco(l.preco)}</td><td class="${cor(l.var24h)}">${pct(l.var24h)}</td>
        <td class="${cor(l.tendencia)}">${l.tendencia > 0 ? '▲ alta' : l.tendencia < 0 ? '▼ baixa' : 'indefinida'}</td>
        <td>${num(l.rsi, 0)}</td><td>${l.volume == null ? '–' : num(l.volume, 1) + 'x'}</td><td>${num(l.atrPct * 100, 1)}%</td><td>${pct(l.funding, 4)}</td></tr>`).join('')}</tbody>`;
    const f = D.sinais.filter((s) => s.estado === 'fechada');
    $('fechados').innerHTML = `<thead><tr><th>Moeda</th><th>Lado</th><th>Regra</th><th>Entrada</th><th>Saída</th><th>Motivo</th><th>Resultado</th></tr></thead><tbody>${
      f.length ? f.map((s) => `<tr><td>${esc(s.moeda)}</td><td>${lado(s.direcao)}</td><td>${esc(nomeRegra(s.regra))}</td><td>${preco(s.entrada)}</td><td>${preco(s.saida)}</td><td>${esc(s.motivo)}</td><td class="${cor(s.retorno)}">${pct(s.retorno, 2)}</td></tr>`).join('')
        : '<tr><td class="vazio" colspan="7">Ainda não há sinais encerrados. Cada um leva até 72 horas.</td></tr>'}</tbody>`;
  }

  // ── calculadora ──
  function calcular() {
    const v = (id) => parseFloat($(id).value);
    const saldo = v('c-saldo'), risco = v('c-risco') / 100, d = v('c-dir'), e = v('c-entrada'), st = v('c-stop'), L = v('c-alav');
    const out = $('c-out');
    if (![saldo, risco, e, st, L].every((x) => x > 0) || L < 1) { out.innerHTML = '<p class="dim">Preencha entrada e stop para calcular.</p>'; return; }
    if (d * (e - st) <= 0) { out.innerHTML = `<p class="baixa">Em um ${d > 0 ? 'long, o stop fica abaixo' : 'short, o stop fica acima'} da entrada.</p>`; return; }
    const custo = 0.002, mm = 0.005, dist = Math.abs(st / e - 1), perda = saldo * risco;
    const pos = perda / (dist + custo), margem = pos / L;
    const liq = d > 0 ? e * (1 - 1 / L + mm) : e * (1 + 1 / L - mm);
    const antes = d * (liq - st) >= 0;
    const a = [];
    if (antes) a.push('A liquidação vem antes do stop: você perderia toda a margem. Diminua a alavancagem.');
    if (margem > saldo) a.push('Seu saldo não cobre a margem dessa posição. Diminua o risco ou afaste menos o stop.');
    out.innerHTML = `<dl><dt>Tamanho da posição</dt><dd><b>${num(pos)} USDT</b></dd>
      <dt>Quantidade</dt><dd>${preco(pos / e)}</dd><dt>Margem usada</dt><dd>${num(margem)} USDT</dd>
      <dt>Perda se bater no stop</dt><dd>${num(perda)} USDT</dd>
      <dt>Liquidação aproximada</dt><dd class="${antes ? 'baixa' : ''}">${liq > 0 ? preco(liq) : 'não se aplica'}</dd></dl>
      ${a.map((t) => `<p class="baixa">${t}</p>`).join('')}`;
  }
  $('calc').addEventListener('input', calcular);
  $('calc').addEventListener('submit', (e) => e.preventDefault());
  $('ativos').addEventListener('click', (ev) => {
    const b = ev.target.closest('[data-usar]');
    if (!b) return;
    const x = JSON.parse(b.dataset.usar);
    $('c-dir').value = x.d; $('c-entrada').value = +x.e.toPrecision(8); $('c-stop').value = +x.st.toPrecision(8);
    calcular(); $('calc').scrollIntoView({ block: 'center' }); $('c-saldo').focus({ preventScroll: true });
  });

  // ── avisos ──
  const pode = 'Notification' in window;
  function botaoAviso() {
    const b = $('notificar'), i = $('notificar-info');
    if (!pode) { b.hidden = true; return; }
    b.hidden = Notification.permission === 'granted';
    i.hidden = Notification.permission === 'default';
    i.textContent = Notification.permission === 'granted'
      ? 'Avisos ligados. Eles chegam enquanto esta página estiver aberta em alguma aba.'
      : 'Os avisos estão bloqueados. Libere as notificações deste site nas configurações do navegador.';
  }
  $('notificar').onclick = async () => { await Notification.requestPermission(); botaoAviso(); };
  let notificados = new Set(ler('ql_cripto_notificados') || []);
  function notificar(lista) {
    const n = lista.filter((s) => !notificados.has(s.id));
    if (!n.length || !pode || Notification.permission !== 'granted') return;
    try {
      new Notification(`${n.length} sinal(is) em simulação`, { body: n.map((s) => `${s.moeda} ${s.direcao > 0 ? 'long' : 'short'}`).join(', '), icon: '/icons/icon-192.png' });
    } catch { return; /* celular: só o aviso na página */ }
    n.forEach((s) => notificados.add(s.id));
    guardar('ql_cripto_notificados', [...notificados].slice(-500));
  }

  async function carregar() {
    try {
      const r = await fetch('/data/crypto.json', { cache: 'no-cache' });
      if (!r.ok) throw new Error(r.status);
      const j = await r.json();
      const mudou = !D || D.geradoEm !== j.geradoEm;
      D = j; status();
      if (mudou) { const n = novos(); ativos(); regras(); tabelas(); notificar(n); }
    } catch {
      if (D) status();
      else { $('status').className = 'alerta'; $('status').textContent = 'Não foi possível carregar a leitura. A página tenta de novo em 5 minutos.'; }
    }
  }
  botaoAviso(); calcular(); carregar();
  setInterval(carregar, 5 * 60000);
})();
