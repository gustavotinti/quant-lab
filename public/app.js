// QuantLab dashboard — vanilla JS + Firebase Auth (Google) + the Oracle (Gemini).
// The Gemini key is never committed: it is read at runtime from
// window.QL_CONFIG (public/config.js, optionally injected at deploy time).
// Without a key the Oracle stays offline. Long-term target: Firebase AI
// Logic + App Check, so no model key ever reaches the browser.
import { initializeApp } from 'https://www.gstatic.com/firebasejs/12.4.0/firebase-app.js';
import {
  getAuth, GoogleAuthProvider, signInWithPopup,
  signInWithRedirect, getRedirectResult, onAuthStateChanged, signOut,
} from 'https://www.gstatic.com/firebasejs/12.4.0/firebase-auth.js';
import {
  getFirestore, doc, getDoc, setDoc, updateDoc, onSnapshot,
} from 'https://www.gstatic.com/firebasejs/12.4.0/firebase-firestore.js';

const app = initializeApp({
  projectId: 'quantlab-lde',
  appId: '1:1025412444243:web:e1fcf413f6144e524a96a6',
  apiKey: 'AIzaSyA1EcBYGb5sdH9KEqfmDFaWQrUQGSyO7fk',
  authDomain: 'quantlab-lde.firebaseapp.com',
});
const auth = getAuth(app);
const db = getFirestore(app);

const $ = (id) => document.getElementById(id);
const els = {
  login: $('btn-login'), loginHero: $('btn-login-hero'), heroHint: $('hero-hint'),
  userChip: $('user-chip'), userPhoto: $('user-photo'), userName: $('user-name'),
  logout: $('btn-logout'), dash: $('dash'), hero: $('hero'),
  macro: $('macro-strip'), resumo: $('resumo'), ranking: $('ranking'),
  placar: $('placar'), cards: $('cards'), hipoteses: $('hipoteses'),
  tabs: $('tabs'), filters: $('filters'), updated: $('updated-at'),
  toast: $('toast'),
};

// ── formatação (en-US) ────────────────────────────────────────────────
const fmtNum = (v, d = 2) => v == null ? '—'
  : new Intl.NumberFormat('en-US', { minimumFractionDigits: d, maximumFractionDigits: d }).format(v);
const fmtPct = (v, d = 1, sign = true) => v == null ? '—'
  : `${sign && v > 0 ? '+' : ''}${new Intl.NumberFormat('en-US',
      { minimumFractionDigits: d, maximumFractionDigits: d }).format(v * 100)}%`;
const fmtData = (iso) => { if (!iso) return ''; const [y,m,d] = iso.split('-'); return `${m}/${d}/${y}`; };
// O pipeline roda em UTC; um ISO sem offset (ex.: '2026-07-19T20:57:43')
// seria lido como hora LOCAL pelo JS — trata-se como UTC acrescentando 'Z'.
const parseUtc = (s) => {
  if (!s) return null;
  const d = new Date(/[zZ]$|[+-]\d\d:?\d\d$/.test(s) ? s : s + 'Z');
  return isNaN(d) ? null : d;
};
const esc = (s) => String(s).replace(/[&<>"']/g,
  (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function toast(msg, ms = 6000) {
  els.toast.textContent = msg;
  els.toast.classList.remove('hidden');
  clearTimeout(toast._t);
  toast._t = setTimeout(() => els.toast.classList.add('hidden'), ms);
}

// ── ícones temáticos (SVG inline, sem emoji) ──────────────────────────
const ICONS = {
  shield: '<path d="M12 3l7 3v5c0 4.5-3 8-7 10-4-2-7-5.5-7-10V6z"/>',
  scales: '<path d="M12 4v16M8 20h8M4 8h16"/><path d="M7 8l-3 5a3 3 0 0 0 6 0zM17 8l-3 5a3 3 0 0 0 6 0z"/>',
  bolt: '<path d="M13 2L5 13h5l-1 9 8-11h-5z"/>',
  target: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4"/><circle cx="12" cy="12" r="1" fill="currentColor" stroke="none"/>',
  bank: '<path d="M3 9.5l9-5.5 9 5.5M5 10v7M9.5 10v7M14.5 10v7M19 10v7M3 19.5h18"/>',
  alert: '<path d="M12 4.5l8.5 15h-17z"/><path d="M12 10v4M12 17.2v.3"/>',
  stop: '<circle cx="12" cy="12" r="8.5"/><path d="M9 9l6 6M15 9l-6 6"/>',
  check: '<circle cx="12" cy="12" r="8.5"/><path d="M8.5 12.5l2.5 2.5 4.5-5.5"/>',
  flag: '<path d="M6 21V4h11.5l-2.2 4 2.2 4H6"/>',
  up: '<path d="M4 17l5.5-5.5 3.5 3L19 8"/><path d="M13.5 8H19v5.5"/>',
  down: '<path d="M4 8l5.5 5.5 3.5-3L19 17"/><path d="M13.5 17H19v-5.5"/>',
  chart: '<path d="M4 20V4M4 20h16"/><path d="M8.5 16v-5M12.5 16V8M16.5 16v-3"/>',
  chevron: '<path d="M9 6.5l5.5 5.5L9 17.5"/>',
  book: '<path d="M5 5a2 2 0 0 1 2-2h12v16H7a2 2 0 0 0-2 2z"/><path d="M5 19a2 2 0 0 1 2-2h12"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7.5V12l3 2"/>',
};
const icon = (n, cls = '') =>
  `<svg class="ic ${cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor"
    stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"
    aria-hidden="true">${ICONS[n] || ''}</svg>`;

// ── auth ──────────────────────────────────────────────────────────────
async function login() {
  try {
    await signInWithPopup(auth, new GoogleAuthProvider());
  } catch (e) {
    if (e.code === 'auth/popup-blocked' || e.code === 'auth/internal-error' ||
        e.code === 'auth/operation-not-supported-in-this-environment') {
      // popup bloqueado (comum no mobile/PWA) → tenta o fluxo por redirect
      try {
        await signInWithRedirect(auth, new GoogleAuthProvider());
      } catch (e2) {
        toast('Sign-in failed: ' + (e2.code || e2.message));
      }
    } else if (e.code === 'auth/operation-not-allowed' || e.code === 'auth/configuration-not-found') {
      toast('Google sign-in is not enabled in the Firebase console ' +
            '(Authentication → Sign-in method → Google).', 9000);
    } else if (e.code === 'auth/unauthorized-domain') {
      toast('This domain is not authorized in Firebase Auth.', 9000);
    } else if (e.code !== 'auth/popup-closed-by-user' && e.code !== 'auth/cancelled-popup-request') {
      toast('Sign-in failed: ' + (e.code || e.message));
    }
  }
}
getRedirectResult(auth).catch((e) => {
  if (e.code !== 'auth/no-auth-event') toast('Sign-in failed: ' + (e.code || e.message));
});
els.login.onclick = login;
els.loginHero.onclick = login;
els.logout.onclick = () => signOut(auth);

onAuthStateChanged(auth, (user) => {
  const logged = !!user;
  els.login.classList.toggle('hidden', logged);
  els.loginHero.classList.toggle('hidden', logged);
  els.heroHint.classList.toggle('hidden', logged);
  els.userChip.classList.toggle('hidden', !logged);
  els.dash.classList.toggle('hidden', !logged);
  els.hero.classList.toggle('hidden', logged);
  $('fab-oraculo').classList.toggle('hidden', !logged);
  if (logged) {
    els.userPhoto.src = user.photoURL || '';
    els.userName.textContent = (user.displayName || user.email || '').split(' ')[0];
    if (user.email === ADMIN_EMAIL) montarAdmin();
    registrarUsuario(user).then((banido) => {
      if (banido) return; // registrarUsuario já bloqueou a tela
      loadData();
      carregarPortfolioEtoro();
      escutarRatesEtoro();
      pollCripto();
      // re-login na mesma aba: loadData() sai cedo (DATA já existe), então
      // a bola de cristal retoma o loop pausado no logout (tick preservado)
      _cristalRodar();
    });
  } else {
    // bola de cristal fora da tela: PAUSA o rAF (sem jogar o tick fora —
    // o painel fica escondido e _cristalRodar() retoma no próximo login)
    _cristalRodar();
  }
});

// ── plataforma multiusuário: registro no 1º login + banimento ─────────
const ADMIN_EMAIL = 'gustavo.a.tinti3@gmail.com';
async function registrarUsuario(user) {
  try {
    const ref = doc(db, 'users', user.uid);
    const snap = await getDoc(ref);
    if (!snap.exists()) {
      await setDoc(ref, {
        email: user.email || '', nome: user.displayName || '',
        foto: user.photoURL || '', criadoEm: new Date().toISOString(),
        ultimoAcesso: new Date().toISOString(), banido: false,
      });
      return false;
    }
    const d = snap.data();
    if (d.banido) {
      els.dash.classList.add('hidden');
      els.hero.classList.remove('hidden');
      $('fab-oraculo').classList.add('hidden');
      toast('This account has been suspended by QuantLab moderation.', 12000);
      setTimeout(() => signOut(auth), 2500);
      return true;
    }
    updateDoc(ref, { ultimoAcesso: new Date().toISOString() }).catch(() => {});
    return false;
  } catch (_) { return false; /* offline: não bloqueia */ }
}

// ── painel admin (só o dono vê o atalho; a lista vive em /admin.html) ─
function montarAdmin() {
  $('btn-admin')?.classList.remove('hidden');
}

// ── cotações eToro AO VIVO (listener em tempo real) ───────────────────
// O pipeline grava private/rates; o painel do dono ouve o documento e
// atualiza preço + entrada/stop/alvo NA HORA que uma cotação nova chega —
// sem recarregar. Fallback: fechamento do dia (o.preco) quando não há live.
let LIVE_RATES = null, LIVE_RATES_AT = null, _ratesUnsub = null;
function escutarRatesEtoro() {
  if (_ratesUnsub) return; // já escutando
  try {
    _ratesUnsub = onSnapshot(doc(db, 'private', 'rates'), (snap) => {
      const d = snap.exists() ? snap.data() : null;
      LIVE_RATES = d?.rates || null;
      LIVE_RATES_AT = d?.atualizadoEm || null;
      // só o ranking usa cotação ao vivo (o radar não) — re-render estável:
      // linhas abertas e foco ficam, números animam do valor anterior
      if (DATA) renderRanking();
    }, () => { /* sem permissão/offline: segue no fechamento */ });
  } catch (_) { /* SDK indisponível: segue no fechamento */ }
}
// ── cripto AO VIVO de verdade (CoinGecko, 60s, grátis) ────────────────
// Cripto negocia 24/7 e é a maioria das ordens do radar; o eToro do
// pipeline refresca a cada ~2h. O navegador busca as 10 criptos numa
// única chamada por minuto (só com a aba visível) — sem chave, sem custo.
const CG_IDS = {
  bitcoin: 'bitcoin', ethereum: 'ethereum', xrp: 'ripple',
  solana: 'solana', cardano: 'cardano', litecoin: 'litecoin',
  bitcoincash: 'bitcoin-cash', chainlink: 'chainlink',
  dogecoin: 'dogecoin', polkadot: 'polkadot',
};
let CG_RATES = null, CG_AT = 0;
async function pollCripto() {
  try {
    const ids = [...new Set(Object.values(CG_IDS))].join(',');
    const r = await fetch(
      `https://api.coingecko.com/api/v3/simple/price?ids=${ids}&vs_currencies=usd`);
    if (!r.ok) return;
    const j = await r.json();
    const out = {};
    for (const [ourId, cg] of Object.entries(CG_IDS)) {
      const px = j[cg]?.usd;
      if (px != null) out[ourId] = px;
    }
    if (Object.keys(out).length) {
      CG_RATES = out;
      CG_AT = Date.now();
      if (DATA) renderRanking();
    }
  } catch (_) { /* offline/limite: segue no eToro/fechamento */ }
}
setInterval(() => {
  if (DATA && document.visibilityState === 'visible') pollCripto();
}, 60000);

// preço de referência ao vivo: cripto 60s > eToro (pipeline) > null
// (o chamador cai no fechamento do dia quando null)
function precoLive(id) {
  if (CG_RATES && CG_RATES[id] != null && Date.now() - CG_AT < 5 * 60000) {
    return { px: CG_RATES[id], rotulo: 'crypto live' };
  }
  const r = LIVE_RATES && LIVE_RATES[id];
  const px = r ? (r.preco ?? r.ask ?? r.bid ?? null) : null;
  if (px != null) return { px, rotulo: `eToro ${idadeLive()}` };
  return null;
}
function idadeLive() {
  if (!LIVE_RATES_AT) return '';
  const at = typeof LIVE_RATES_AT === 'string' ? parseUtc(LIVE_RATES_AT) : new Date(LIVE_RATES_AT);
  if (!at || isNaN(at)) return '';
  const min = Math.round((Date.now() - at) / 60000);
  return min < 1 ? 'now' : min < 60 ? `${min}m ago` : `${Math.round(min / 60)}h ago`;
}

// ── portfólio real do eToro (privado, lido do Firestore) ──────────────
let etoroPortfolio = null; // { atualizadoEm, posicoes:[...] }
async function carregarPortfolioEtoro() {
  try {
    const snap = await getDoc(doc(db, 'private', 'portfolio'));
    etoroPortfolio = snap.exists() ? snap.data() : null;
  } catch (_) {
    etoroPortfolio = null; // sem permissão (outro usuário) ou offline
  }
  if (DATA) { renderEtoroPortfolio(); }
}

// ── dados ─────────────────────────────────────────────────────────────
let DATA = null;
let horizonte = 'curto';
let filtro = 'todos';

async function loadData() {
  if (DATA) return;
  try {
    const r = await fetch('/data/dashboard.json', { cache: 'no-cache' });
    DATA = await r.json();
  } catch {
    toast('Could not load the dashboard data.');
    return;
  }
  atualizarTopo();
  renderMacro();
  render();
  renderPlacar();
  renderRadar();
  renderHipoteses();
  preencherFormAtivos();
  renderPosicoes();
  sincronizarOraculo(false);
  if (location.hash.startsWith('#a=')) openModal(location.hash.slice(3));
}

function atualizarTopo() {
  // data e hora saem do MESMO Date (UTC → fuso do visitante)
  const g = parseUtc(DATA.geradoEm);
  const gerado = g
    ? `${g.toLocaleDateString('en-US', { month: '2-digit', day: '2-digit', year: 'numeric' })} ` +
      g.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit', timeZoneName: 'short' })
    : '';
  els.updated.innerHTML =
    `<span class="live-badge"><i></i>LIVE</span> ` +
    `data through ${fmtData(DATA.ultimaObservacao)}` +
    (gerado ? ` · generated ${gerado}` : '');
}

// auto-refresh: o pipeline roda na nuvem a cada 2h — o painel se
// atualiza sozinho quando sai versão nova (verifica a cada 5 min)
setInterval(async () => {
  if (!DATA) return;
  // portfólio real do eToro (P&L acompanha as atualizações do pipeline)
  carregarPortfolioEtoro();
  try {
    const r = await fetch('/data/dashboard.json', { cache: 'no-cache' });
    const novo = await r.json();
    if (novo.geradoEm && novo.geradoEm !== DATA.geradoEm) {
      DATA = novo;
      renderMacro();
      render(false); // refresh: mantém linhas abertas; números partem do valor anterior
      renderPlacar();
      renderRadar();
      renderHipoteses();
      renderPosicoes();
      sincronizarOraculo();
      atualizarTopo();
      toast('Data refreshed automatically.');
    }
  } catch { /* offline/transiente: tenta de novo no próximo ciclo */ }
}, 5 * 60 * 1000);

// ── macro strip ───────────────────────────────────────────────────────
const dirTxt = { subindo: ['▲ rising', 'up'], caindo: ['▼ falling', 'down'], estavel: ['◆ stable', 'flat'] };
function renderMacro() {
  const m = DATA.macro;
  if (!m) return;
  // [chave, rótulo, valorNumérico|null, casas, sufixo, subtítulo-tendência]
  const items = [
    ['selic', 'Selic', m.selic, 2, '%', dirTxt[m.selicDirecao]],
    ['ipca12m', 'CPI (BR) 12m', m.ipca12m == null ? null : m.ipca12m * 100, 1, '%', dirTxt[m.inflacaoTendencia]],
    ['juroReal', 'Real rate (BR)', m.juroReal == null ? null : m.juroReal * 100, 1, '%/yr', null],
    ['dolar', 'USD/BRL', m.dolar, 2, '', null],
    ['us10y', '10y Treasury', m.us10y, 2, '%', m.us10yDirecao ? dirTxt[m.us10yDirecao] : null],
    ['dxy', 'Global USD', null, 0, '',
      m.dxyForte == null ? null : (m.dxyForte ? ['DXY > SMA-200', 'down'] : ['DXY < SMA-200', 'up'])],
  ];
  if (m.juroRealEua != null) items.push(['juroRealEua', 'US real rate', m.juroRealEua * 100, 1, '%/yr',
    m.juroRealEua < 0 ? ['negative — favors gold/crypto', 'up'] : null]);
  if (m.curva2s10s != null) items.push(['curva2s10s', 'US 2s10s curve', m.curva2s10s, 2, ' pp',
    m.curva2s10s < 0 ? ['inverted — late cycle', 'down'] : ['normal', 'up']]);

  // variação desde a ÚLTIMA atualização (persistida por geradoEm no localStorage)
  const cur = {};
  for (const it of items) if (it[2] != null) cur[it[0]] = it[2];
  let deltas = {};
  try {
    const store = JSON.parse(localStorage.getItem('ql_macro_prev') || 'null');
    if (store && store.geradoEm === DATA.geradoEm) {
      deltas = store.deltas || {};
    } else {
      if (store && store.vals) for (const k in cur)
        if (store.vals[k] != null) deltas[k] = +(cur[k] - store.vals[k]).toFixed(4);
      localStorage.setItem('ql_macro_prev',
        JSON.stringify({ geradoEm: DATA.geradoEm, vals: cur, deltas }));
    }
  } catch (_) { /* localStorage indisponível */ }

  const nf2 = (v, dec) => new Intl.NumberFormat('en-US',
    { minimumFractionDigits: dec, maximumFractionDigits: dec }).format(v);

  const html = items.map(([k, lbl, cu, dec, suf, dir]) => {
    let val;
    if (cu != null) {
      const d = deltas[k];
      const mostra = d != null && Math.abs(d) >= 0.5 * Math.pow(10, -dec);
      const delta = mostra
        ? `<span class="delta ${d > 0 ? 'up' : 'down'}" title="since last update">${d > 0 ? '▲' : '▼'} ${nf2(Math.abs(d), dec)}</span>`
        : '';
      val = `<span data-cu="${cu}" data-cu-dec="${dec}" data-cu-suf="${suf}">${nf2(cu, dec)}${suf}</span>${delta}`;
    } else {
      val = m.dxyForte == null ? '—' : (m.dxyForte ? 'strong' : 'weak');
    }
    return `<div class="mstat" data-id="${k}">
      <div class="lbl">${lbl}</div>
      <div class="val">${val}</div>
      ${dir ? `<div class="sub ${dir[1]}">${dir[0]}</div>` : '<div class="sub">&nbsp;</div>'}
    </div>`;
  }).join('');
  renderEstavel(els.macro, html);
}

// ── cards de oportunidade ─────────────────────────────────────────────
const badgeTxt = { compra: '▲ LONG · BUY', venda: '▼ SHORT · SELL', neutro: '· NEUTRAL' };
const effClass = (v) => v == null ? 'bad' : v >= 0.6 ? 'good' : v >= 0.45 ? 'mid' : 'bad';

function sparkSvg(o) {
  const raw = DATA.charts?.[o.id]?.v?.filter((x) => x != null);
  if (!raw || raw.length < 10) return '';
  const v = raw.slice(-52); // ~1 ano
  const min = Math.min(...v), max = Math.max(...v), span = max - min || 1;
  const W = 240, H = 44, P = 3;
  const pts = v.map((x, i) =>
    `${(P + i * (W - 2 * P) / (v.length - 1)).toFixed(1)},${(P + (H - 2 * P) * (1 - (x - min) / span)).toFixed(1)}`);
  const line = 'M' + pts.join('L');
  const up = v[v.length - 1] >= v[0];
  return `<svg class="spark" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" aria-hidden="true">
    <path class="area ${up ? 'aup' : 'adn'}" d="${line}L${W - P},${H}L${P},${H}Z"/>
    <path class="line ${up ? 'up' : 'dn'}" pathLength="1" d="${line}"/></svg>`;
}

function cardHtml(o, i) {
  const dir = o.direcao;
  const neutro = dir === 'neutro';
  const score = neutro ? 0 : o.score;
  const C = 2 * Math.PI * 32;

  // card minimalista — o dossiê completo mora no Raio-X (modal)
  return `
  <div class="card ${neutro ? 'neutro' : ''}" data-dir="${dir}" data-id="${esc(o.id)}"
    role="button" tabindex="0" aria-label="${esc(o.nome)} — open the full X-ray"
    style="transition-delay:${Math.min(i * 45, 400)}ms">
    <div class="card-top">
      <div>
        <h3>${esc(o.nome)}</h3>
        <div class="cat">${esc(o.categoria)} · ${fmtNum(o.preco)}</div>
      </div>
      <span class="badge ${dir}">${badgeTxt[dir]}</span>
    </div>
    <div class="card-mid">
      <div class="ring ${dir}">
        <svg width="64" height="64" viewBox="0 0 74 74">
          <circle class="track" r="32" cx="37" cy="37" fill="none" stroke-width="7"/>
          <circle class="bar" r="32" cx="37" cy="37" fill="none" stroke-width="7"
            stroke-dasharray="${C}" stroke-dashoffset="${C}" data-off="${C * (1 - score / 100)}"/>
        </svg>
        <div class="num">${neutro ? '—' : Math.round(score)}<small>conviction</small></div>
      </div>
      <div class="card-spark">${sparkSvg(o)}</div>
    </div>
  </div>`;
}

function renderResumo() {
  const ops = DATA.horizontes[horizonte].oportunidades;
  const longs = ops.filter((o) => o.direcao === 'compra');
  const shorts = ops.filter((o) => o.direcao === 'venda');
  const topL = longs[0], topS = shorts[0];
  els.resumo.innerHTML = `
    <span><b>${DATA.horizontes[horizonte].label}</b>:</span>
    <span class="r-long">▲ ${longs.length} long</span><span class="dot">·</span>
    <span class="r-short">▼ ${shorts.length} short</span>
    ${topL ? `<span class="dot">·</span><span>top long: <b>${esc(topL.nome)}</b> (${Math.round(topL.score)})</span>` : ''}
    ${topS ? `<span class="dot">·</span><span>top short: <b>${esc(topS.nome)}</b> (${Math.round(topS.score)})</span>` : ''}`;
}

// ── ranking acionável + dimensionamento de posição ───────────────────
// A política de alocação (cortes, risco por trade, tetos, alavancagem)
// vive no DOMÍNIO (quant_engine/PortfolioSizer) e chega pronta no JSON
// como `carteiras` — este cliente não conhece a regra.
let capital = 0;
try { capital = +(localStorage.getItem('ql_capital') || 0) || 0; } catch (_) { /* storage bloqueado */ }
let soEtoro = true; // uso pessoal: só o que dá para executar na conta
let riscoSel = 'moderado'; // perfil GLOBAL: sizing, ranking e Oráculo

// ── controles unificados (perfil, filtros, capital) ───────────────────
$('seg-risco').innerHTML = [
  ['conservador', 'shield', 'Conservative'],
  ['moderado', 'scales', 'Moderate'],
  ['agressivo', 'bolt', 'Aggressive'],
].map(([v, ic, l]) =>
  `<button data-v="${v}" class="${v === riscoSel ? 'active' : ''}">${icon(ic)}<span class="seg-lbl">${l}</span></button>`).join('');
$('seg-risco').addEventListener('click', (e) => {
  const b = e.target.closest('button[data-v]');
  if (!b) return;
  riscoSel = b.dataset.v;
  $('seg-risco').querySelectorAll('button')
    .forEach((x) => x.classList.toggle('active', x === b));
  if (DATA) { renderRanking(); sincronizarOraculo(); }
});

els.filters.innerHTML = `
  <button class="chip active" data-f="todos">All</button>
  <button class="chip chip-long" data-f="compra">▲ LONG</button>
  <button class="chip chip-short" data-f="venda">▼ SHORT</button>
  <button class="chip" data-f="neutro">Neutral</button>
  <button class="chip chip-etoro active" id="chip-etoro"
    title="Only assets with an eToro instrument">${icon('target')} eToro</button>`;
$('chip-etoro').addEventListener('click', () => {
  soEtoro = !soEtoro;
  $('chip-etoro').classList.toggle('active', soEtoro);
  if (DATA) { renderRanking(); sincronizarOraculo(); }
});

const capInput = $('inp-capital');
if (capital > 0) capInput.value = capital;
capInput.addEventListener('input', () => {
  capital = +capInput.value || 0;
  try { localStorage.setItem('ql_capital', String(capital)); } catch (_) { /* storage bloqueado */ }
  if (DATA) { renderRanking(); sincronizarOraculo(); }
});

/// A carteira vem PRONTA do domínio (PortfolioSizer, no pipeline) — aqui
/// só se converte peso→R$ e níveis de preço para exibição. Nenhuma regra
/// de alocação vive no cliente (DDD: fonte única no quant_engine).
function calcularOrdens(hKey) {
  const h = DATA.horizontes[hKey];
  const cart = h.carteiras?.[riscoSel]?.[soEtoro ? 'etoro' : 'todos'];
  const porId = {};
  for (const o of h.oportunidades) porId[o.id] = o;
  if (!cart) {
    return { linhas: [], caixaPct: 1, segurados: [], foraEtoro: [], cortePct: 55 };
  }

  const linhas = (cart.ordens || []).map((w) => {
    const o = porId[w.id];
    if (!o) return null;
    const r = o.recomendacao;
    const stop = r.stopEstimado || 0.05;
    const compra = r.acao === 'comprar';
    const lev = w.alavancagem || 1;
    const exposicao = capital > 0 ? capital * w.peso : null;
    return {
      o,
      peso: w.peso,
      lev,
      valor: exposicao,
      margem: exposicao == null ? null : exposicao / lev,
      stopPreco: o.preco != null
        ? o.preco * (compra ? 1 - stop : 1 + stop) : null,
      alvoPreco: o.preco != null && r.retornoEsperado != null
        ? o.preco * (compra ? 1 + r.retornoEsperado : 1 - r.retornoEsperado)
        : null,
    };
  }).filter(Boolean);

  return {
    linhas,
    caixaPct: cart.caixaPct ?? 1,
    segurados: (cart.segurados || []).map((id) => porId[id]).filter(Boolean),
    foraEtoro: (cart.foraEtoro || []).map((id) => porId[id]).filter(Boolean),
    cortePct: cart.cortePct ?? 55,
  };
}

/// `fresh` = contexto novo (carga inicial / troca de horizonte): cascata de
/// entrada + contagem a partir de 0. Sem `fresh` (tick de cotação, perfil,
/// capital, refresh de dados): linhas abertas e foco são preservados e cada
/// número anima do valor ANTERIOR para o novo.
function renderRanking({ fresh = false } = {}) {
  const { linhas, caixaPct, segurados, foraEtoro, cortePct } =
    calcularOrdens(horizonte);
  const ordens = linhas.map((l) => l.o);

  const hLabel = { curto: 'short term', medio: 'medium term', longo: 'long term' }[horizonte] || horizonte;
  const pLabel = perfilLabel();
  let html = `<div class="rank-head"><h2 class="rank-title">What to do now —
    ${hLabel} · ${pLabel} profile</h2>
    <span class="rank-timer" id="rank-timer" title="All recommendations refresh together when the data pipeline runs (every 2 hours)"></span></div>`;
  if (!ordens.length) {
    html += `<div class="rank-empty">No order clears the ${pLabel} profile's
      accuracy cutoff (${cortePct}%) on this horizon — the lab would
      rather stay out than guess.</div>`;
  } else {
    html += linhas.map((l, i) => {
      const o = l.o;
      const r = o.recomendacao;
      const tk = o.etoro?.ticker;
      const peso = l.peso;
      const valor = l.valor;
      const riscoRs = valor != null ? valor * (r.stopEstimado || 0.05) : null;
      const nivel = (x) => x == null ? '' : fmtNum(x, x >= 100 ? 0 : 2);
      // nível de preço "vivo": só anima quando muda (do valor anterior ao novo)
      const nivelVivo = (x, k) => {
        const dec = x >= 100 ? 0 : 2;
        return `<span data-k="${k}" data-cu="${x}" data-cu-dec="${dec}" data-cu-delta>${fmtNum(x, dec)}</span>`;
      };
      // preço AO VIVO (cripto 60s > eToro > fechamento) — recalcula
      // stop/alvo no preço de agora, não no fechamento de ontem
      const live = precoLive(o.id);
      const compra = r.acao === 'comprar';
      const stopFrac = r.stopEstimado || 0.05;
      const precoRef = live != null ? live.px : o.preco;
      const stopP = precoRef != null ? precoRef * (compra ? 1 - stopFrac : 1 + stopFrac) : l.stopPreco;
      const alvoP = precoRef != null && r.retornoEsperado != null
        ? precoRef * (compra ? 1 + r.retornoEsperado : 1 - r.retornoEsperado)
        : l.alvoPreco;
      const sl = stopP != null && alvoP != null
        ? ` · SL ~<b>${nivelVivo(stopP, 'sl')}</b> · target ~<b>${nivelVivo(alvoP, 'tp')}</b>`
        : '';
      const precoChip = precoRef == null ? '' : (live != null
        ? `<span class="live-px" title="live quote — stop and target recalculated at this price"><i class="live-dot"></i>${nivelVivo(precoRef, 'px')} <small>${esc(live.rotulo)}</small></span>`
        : `<span class="live-px stale" title="daily close — live quote unavailable">${nivel(precoRef)} <small>daily close</small></span>`);
      const sizing = (valor != null
        ? (l.lev > 1
            ? `Invest <b>$${fmtNum(l.margem, 0)}</b> with leverage
               <b>X${l.lev}</b> (exposure $${fmtNum(valor, 0)} ·
               ${fmtPct(peso, 1, false)}) · risk ≈ $${fmtNum(riscoRs, 0)}`
            : `Suggested position: <b>$${fmtNum(valor, 0)}</b>
               (${fmtPct(peso, 1, false)}) · X1
               · risk to the stop ≈ $${fmtNum(riscoRs, 0)}`)
        : `Suggested weight: <b>${fmtPct(peso, 1, false)}</b> of capital
           (enter your capital above to see it in $)`) + sl;
      const kv = (k, v) =>
        `<div class="kv"><div class="k">${k}</div><div class="v">${v}</div></div>`;
      return `<details class="rank-row" data-id="${esc(o.id)}" style="animation-delay:${Math.min(i * 45, 400)}ms">
        <summary>
          <span class="rank-pos">${i + 1}</span>
          <span class="badge ${o.direcao}">${r.acao === 'comprar' ? '▲ BUY' : '▼ SELL'}</span>
          <span class="row-name">${esc(o.nome)}${tk ? `<span class="tick">${esc(tk)}</span>` : ''}${r.origem === 'radar' ? '<span class="tag-radar" title="Order issued by the Peak Radar: stretched technical state + empirical reversal probability in identical historical episodes. ~1-month window, always X1.">radar</span>' : ''}</span>
          <span class="row-ass"><b data-k="acc" data-cu="${Math.round((r.assertividade||0)*100)}" data-cu-suf="%">${fmtPct(r.assertividade, 0, false)}</b><small>accuracy</small></span>
          <span class="chev">${icon('chevron')}</span>
        </summary>
        <div class="row-body">
          ${precoChip ? `<div class="row-live-line">Reference price: ${precoChip}</div>` : ''}
          <div class="kv-grid kv-mini">
            ${kv('Exp. return (' + r.janelaRetorno + ')', fmtPct(r.retornoEsperado))}
            ${kv('Historical base', 'n=' + r.base)}
            ${kv('Estimated stop', r.stopEstimado ? fmtPct(r.stopEstimado, 0, false) : '—')}
            ${kv('Leverage', 'X' + l.lev)}
            ${kv('Conviction', Math.round(o.score) + '/100')}
          </div>
          <p class="row-sizing">${sizing}</p>
          <p class="row-gat">${icon('flag')} ${esc(r.gatilho || '')}${o.etoro?.nota ? ` · <i>${esc(o.etoro.nota)}</i>` : ''}</p>
          <div class="row-actions">
            <button class="btn-exec" data-exec="${esc(o.id)}">I executed on eToro</button>
            <button class="btn-raiox" data-modal="${esc(o.id)}">${icon('chart')} Full X-ray</button>
          </div>
        </div>
      </details>`;
    }).join('');
    html += `<div class="rank-caixa">${icon('bank')} Cash/fixed income:
      <b>${fmtPct(caixaPct, 0, false)}</b>
      ${capital > 0 ? `($${fmtNum(capital * caixaPct, 0)})` : ''} —
      with a ${fmtPct(DATA.macro?.juroReal, 1, false)}/yr real rate, cash
      is a position too.</div>`;
  }
  if (foraEtoro.length) {
    html += `<div class="rank-fora">Approved but with no eToro instrument
      (turn off the eToro filter to see):
      ${foraEtoro.map((o) => esc(o.nome)).join(', ')}.</div>`;
  }
  if (segurados.length) {
    html += `<div class="rank-fora">Signal present but below the profile's
      ${cortePct}% cutoff: ${segurados.map((o) => esc(o.nome)).join(', ')} — stay out.</div>`;
  }
  renderEstavel(els.ranking, html, { fresh });
  atualizarTimer(); // o cabeçalho foi reconstruído: repõe o timer já
}

els.ranking?.addEventListener('click', (e) => {
  const exec = e.target.closest('[data-exec]');
  if (exec) {
    registrarExecucao(exec.dataset.exec);
    return;
  }
  const raiox = e.target.closest('[data-modal]');
  if (raiox) openModal(raiox.dataset.modal);
});

function render(fresh = true) {
  renderResumo();
  renderRanking({ fresh });
  renderCards();
}

function renderCards() {
  const ops = DATA.horizontes[horizonte].oportunidades
    .filter((o) => filtro === 'todos' ? true : o.direcao === filtro)
    .sort((a, b) => (b.direcao !== 'neutro') - (a.direcao !== 'neutro') || b.score - a.score);
  els.cards.innerHTML = ops.length
    ? ops.map(cardHtml).join('')
    : '<p style="color:var(--dimmer);padding:30px 6px">No assets in this filter.</p>';
  requestAnimationFrame(() => requestAnimationFrame(() => {
    els.cards.querySelectorAll('.card').forEach((c) => c.classList.add('vis'));
    els.cards.querySelectorAll('.bar').forEach((b) => { b.style.strokeDashoffset = b.dataset.off; });
  }));
}

els.tabs.addEventListener('click', (e) => {
  const t = e.target.closest('.tab');
  if (!t) return;
  horizonte = t.dataset.h;
  els.tabs.querySelectorAll('.tab').forEach((x) => x.classList.toggle('active', x === t));
  render();
  sincronizarOraculo();
});
els.filters.addEventListener('click', (e) => {
  const c = e.target.closest('.chip');
  if (!c || !c.dataset.f) return; // chips sem data-f têm handler próprio
  filtro = c.dataset.f;
  els.filters.querySelectorAll('.chip[data-f]')
    .forEach((x) => x.classList.toggle('active', x === c));
  renderCards(); // o filtro só afeta os cards — o ranking fica intacto
});

// ── vida nos números: count-up ao aparecer/atualizar ─────────────────
// Parte de `data-cu-from` quando existe (re-render: valor anterior → novo);
// senão de 0. `data-cu-delta` = só anima mudanças (preços não "nascem" de 0).
const _reduz = matchMedia('(prefers-reduced-motion: reduce)').matches;
function countUp(el) {
  const to = parseFloat(el.dataset.cu);
  if (!isFinite(to)) return;
  el._cuVal = to;
  const fromAttr = parseFloat(el.dataset.cuFrom);
  const temAnterior = isFinite(fromAttr);
  if (!temAnterior && el.hasAttribute('data-cu-delta')) return;
  const from = temAnterior ? fromAttr : 0;
  if (_reduz || from === to) return; // o HTML já traz o valor final formatado
  const dec = +(el.dataset.cuDec || 0), suf = el.dataset.cuSuf || '';
  const t0 = performance.now(), dur = temAnterior ? 650 : 800;
  const nfCu = new Intl.NumberFormat('en-US',
    { minimumFractionDigits: dec, maximumFractionDigits: dec });
  const fmt = (v) => nfCu.format(v) + suf;
  const step = (now) => {
    if (!el.isConnected) return; // substituído por um re-render
    const k = Math.max(0, Math.min(1, (now - t0) / dur));
    el._cuVal = from + (to - from) * (1 - Math.pow(1 - k, 3));
    el.textContent = fmt(el._cuVal);
    if (k < 1) requestAnimationFrame(step);
    else { el._cuVal = to; el.textContent = fmt(to); }
  };
  el._cuVal = from;
  el.textContent = fmt(from);
  requestAnimationFrame(step);
}
function animateCounts(root) {
  (root || document).querySelectorAll('[data-cu]').forEach(countUp);
}

// ── re-render estável ─────────────────────────────────────────────────
// Reconstrói um container via innerHTML mantendo o que o usuário vê:
// <details> abertos (por data-id), foco do teclado (mesmo controle na mesma
// linha) e o valor exibido de cada contador (chave: data-id da linha +
// data-k + ordem). `fresh` descarta tudo (contexto novo).
function _chavesCu(root) {
  const vistos = new Map();
  return [...root.querySelectorAll('[data-cu]')].map((el) => {
    const base = `${el.closest('[data-id]')?.dataset.id ?? ''}|${el.dataset.k ?? ''}`;
    const n = vistos.get(base) || 0;
    vistos.set(base, n + 1);
    return [el, `${base}|${n}`];
  });
}
const _FOCAVEIS = 'summary, button, a[href], input, select, textarea, [tabindex]';
function renderEstavel(root, html, { fresh = false } = {}) {
  const tinhaConteudo = root.childElementCount > 0;
  const antes = new Map(), abertos = new Set();
  let foco = null;
  if (!fresh && tinhaConteudo) {
    for (const [el, k] of _chavesCu(root)) {
      const v = el._cuVal ?? parseFloat(el.dataset.cu);
      if (isFinite(v)) antes.set(k, v);
    }
    root.querySelectorAll('details[open][data-id]')
      .forEach((d) => abertos.add(d.dataset.id));
    const a = document.activeElement;
    const linha = a && root.contains(a) ? a.closest('[data-id]') : null;
    if (linha) {
      foco = { id: linha.dataset.id,
        i: [...linha.querySelectorAll(_FOCAVEIS)].indexOf(a) };
    }
  }
  root.innerHTML = html;
  // refresh não repete a cascata de entrada das linhas
  root.classList.toggle('no-anim', !fresh && tinhaConteudo);
  if (abertos.size) {
    root.querySelectorAll('details[data-id]').forEach((d) => {
      if (abertos.has(d.dataset.id)) d.open = true;
    });
  }
  for (const [el, k] of _chavesCu(root)) {
    if (antes.has(k)) el.dataset.cuFrom = antes.get(k);
  }
  animateCounts(root);
  if (foco) {
    const linha = [...root.querySelectorAll('[data-id]')]
      .find((x) => x.dataset.id === foco.id);
    const alvo = linha && (foco.i >= 0
      ? linha.querySelectorAll(_FOCAVEIS)[foco.i] : linha);
    alvo?.focus?.({ preventScroll: true });
  }
}

// ── temporizador: quando as recomendações atualizam (pipeline 2h) ─────
// O cron roda no minuto :17 das horas PARES (UTC). Contagem regressiva até
// o próximo horário agendado; ao passar, o polling de 5 min traz os dados.
function _proxSlotMs() {
  const now = Date.now();
  const d = new Date(now);
  d.setUTCMinutes(17, 0, 0);
  while (d.getTime() <= now || d.getUTCHours() % 2 !== 0) {
    d.setTime(d.getTime() + 3600000);
    d.setUTCMinutes(17, 0, 0);
  }
  return d.getTime();
}
function _fmtDur(ms) {
  const s = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), ss = s % 60;
  const p2 = (n) => String(n).padStart(2, '0');
  return h > 0 ? `${h}:${p2(m)}:${p2(ss)}` : `${m}:${p2(ss)}`;
}
function atualizarTimer() {
  const el = document.getElementById('rank-timer');
  if (!el || !DATA) return;
  const rem = _proxSlotMs() - Date.now();
  if (rem > 4000) {
    el.classList.remove('soon');
    el.innerHTML = `${icon('clock')}<span>next update in <b>${_fmtDur(rem)}</b></span>`;
  } else {
    el.classList.add('soon');
    el.innerHTML = `${icon('clock')}<span>refreshing…</span>`;
  }
}
setInterval(atualizarTimer, 1000);

// ── placar do sistema (Motor de Track Record) ─────────────────────────
// Só EXIBE o que o domínio mediu: desempenho real das ordens emitidas ao
// vivo, separando fechados (resultado real) de abertos (mark-to-market).
function sparkArr(v0) {
  const v = (v0 || []).filter((x) => x != null);
  if (v.length < 3) return '';
  const min = Math.min(...v), max = Math.max(...v), span = max - min || 1;
  const W = 180, H = 36, P = 3;
  const pts = v.map((x, i) =>
    `${(P + i * (W - 2 * P) / (v.length - 1)).toFixed(1)},${(P + (H - 2 * P) * (1 - (x - min) / span)).toFixed(1)}`);
  const line = 'M' + pts.join('L');
  const up = v[v.length - 1] >= v[0];
  return `<svg class="spark" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" aria-hidden="true">
    <path class="area ${up ? 'aup' : 'adn'}" d="${line}L${W - P},${H}L${P},${H}Z"/>
    <path class="line ${up ? 'up' : 'dn'}" pathLength="1" d="${line}"/></svg>`;
}

function renderPlacar() {
  const el = els.placar;
  if (!el) return;
  const p = DATA.placar;
  if (!p || !p.totalSinais) {
    el.innerHTML = `<div class="placar-empty">The lab has started logging
      live-issued calls. The REAL hit rate appears as each window
      completes (short 3m; medium/long 12m) — no result is anticipated.</div>`;
    return;
  }
  const H = p.porHorizonte || {};
  const cards = ['curto', 'medio', 'longo'].filter((k) => H[k]).map((k) => {
    const h = H[k];
    const fech = h.nFechados > 0;
    const hit = fech ? fmtPct(h.hitRate, 0, false) : '—';
    const hitCls = fech ? (h.hitRate >= 0.5 ? 'good' : 'bad') : '';
    const prev = h.assertividadePrevista != null
      ? fmtPct(h.assertividadePrevista, 0, false) : '—';
    return `<div class="placar-card" data-id="${k}">
      <div class="pc-top"><span class="pc-lbl">${esc(h.label)}</span>
        <span class="pc-n">${h.nFechados} closed</span></div>
      <div class="pc-hit ${hitCls}"><b${fech ? ` data-cu="${Math.round((h.hitRate||0)*100)}" data-cu-suf="%"` : ''}>${hit}</b><small>real hit rate</small></div>
      <div class="pc-spark">${fech ? sparkArr(h.equity) : ''}</div>
      <div class="pc-kvs">
        <span>avg return <b>${fech ? fmtPct(h.retornoMedio) : '—'}</b></span>
        <span>predicted <b>${prev}</b></span>
      </div>
      ${h.nAbertos ? `<div class="pc-open">${h.nAbertos} open${
        h.plAberto != null ? ` · avg P&L ${fmtPct(h.plAberto)}` : ''}</div>` : ''}
    </div>`;
  }).join('');

  let calib = '';
  if (p.calibracao && p.calibracao.length) {
    calib = `<div class="placar-calib">
      <div class="pcal-h">Predicted × realized
        <span class="h2-sub">does the accuracy we promised match what
        actually happened?</span></div>
      <div class="pcal-rows">${p.calibracao.map((f) => {
        const de = Math.round(f.de * 100);
        const ate = Math.min(100, Math.round(f.ate * 100));
        return `<div class="pcal-row">
          <span class="pcal-band">${de}–${ate}%</span>
          <span class="pcal-bar" title="light bar = predicted · bright bar = realized">
            <i class="prev" style="width:${Math.round(f.previsto * 100)}%"></i>
            <i class="real" style="width:${Math.round(f.real * 100)}%"></i></span>
          <span class="pcal-val">real <b>${fmtPct(f.real, 0, false)}</b> · n=${f.n}</span>
        </div>`;
      }).join('')}</div></div>`;
  }

  const desde = p.desde ? ` since ${fmtData(p.desde)}` : '';
  const foot = p.totalFechados === 0
    ? `<div class="placar-foot">Still measuring: <b>${p.totalSinais}</b> open
       signals${desde}. Real hit rates appear as each window completes —
       the lab does not anticipate results.</div>`
    : `<div class="placar-foot"><b>${p.totalFechados}</b> of ${p.totalSinais}
       signals have completed their window${desde}. Closed = real results
       (count toward the hit rate); open = marked to market.</div>`;

  renderEstavel(el, `<div class="placar-grid">${cards}</div>${calib}${foot}`);
}

// ── hipóteses ─────────────────────────────────────────────────────────
function renderHipoteses() {
  const hs = DATA.hipoteses || [];
  els.hipoteses.innerHTML = hs.length ? hs.map((h) => `
    <div class="hip">
      <div class="rel">${esc(h.causa)} <b>→</b> ${esc(h.efeito)}</div>
      <span class="m">lag ${h.lagMeses}mo</span>
      <span class="m">ρ train ${fmtNum(h.rhoTreino)}</span>
      <span class="m">ρ test ${fmtNum(h.rhoTeste)}</span>
      <span class="st ${h.status}">${h.status}</span>
    </div>`).join('')
    : '<p style="color:var(--dimmer)">No hypotheses published yet.</p>';
}

// ── modal raio-X do ativo ─────────────────────────────────────────────
const modalEl = $('modal');
const modalBody = $('modal-body');

// Quem abriu o Raio-X recebe o foco de volta. Ranking/radar/cards/posições
// re-renderizam com o modal aberto (poll de 60s, snapshot de cotações,
// refresh de dados), então guardamos também COMO reencontrar o gatilho:
// um seletor pelo id do ativo, escopado no contêiner estável mais próximo.
let _modalOrigem = null; // { el, sel, escopo }
function _origemDoFoco() {
  const el = document.activeElement;
  if (!el || el === document.body) return null;
  let sel = null;
  if (el.matches('[data-modal]')) sel = `[data-modal="${CSS.escape(el.dataset.modal)}"]`;
  else if (el.matches('.card[data-id]')) sel = `.card[data-id="${CSS.escape(el.dataset.id)}"]`;
  const escopo = sel ? el.parentElement?.closest('[id]')?.id || null : null;
  return { el, sel, escopo };
}
function _reencontrarOrigem(o) {
  if (!o) return null;
  if (o.el.isConnected) return o.el;
  if (!o.sel) return null;
  const base = o.escopo && document.getElementById(o.escopo);
  return (base && base.querySelector(o.sel)) || document.querySelector(o.sel);
}
function closeModal() {
  if (modalEl.classList.contains('hidden')) return;
  modalEl.classList.add('hidden');
  if (location.hash.startsWith('#a=')) {
    history.replaceState(null, '', location.pathname);
  }
  _reencontrarOrigem(_modalOrigem)?.focus({ preventScroll: true });
  _modalOrigem = null;
}
$('modal-close').onclick = closeModal;
$('modal-back').onclick = closeModal;
document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
  if (!modalEl.classList.contains('hidden')) closeModal();
  else if (!$('chat-panel').classList.contains('hidden')) fecharChat();
});

function bigChartSvg(o) {
  const c = DATA.charts?.[o.id];
  if (!c?.v?.length) return '';
  const v = c.v, sm = c.s, ds = c.d;
  const all = v.concat(sm).filter((x) => x != null);
  if (all.length < 10) return '';
  const min = Math.min(...all), max = Math.max(...all), span = max - min || 1;
  const W = 700, H = 240, L = 8, R = 8, T = 12, B = 24;
  const X = (i) => (L + i * (W - L - R) / (v.length - 1)).toFixed(1);
  const Y = (x) => (T + (H - T - B) * (1 - (x - min) / span)).toFixed(1);
  const path = (arr) => arr.map((x, i) => x == null ? ''
    : `${i === 0 || arr[i - 1] == null ? 'M' : 'L'}${X(i)},${Y(x)}`).join('');
  const last = v.length - 1;
  return `<svg class="bigchart" viewBox="0 0 ${W} ${H}">
      <path class="smaln" d="${path(sm)}"/>
      <path class="price" d="${path(v)}"/>
      ${v[last] == null ? '' : `<circle cx="${X(last)}" cy="${Y(v[last])}" r="4" fill="#4f9cff"/>`}
      <text class="axis" x="${L}" y="${H - 8}">${fmtData(ds[0])}</text>
      <text class="axis" x="${W - R}" y="${H - 8}" text-anchor="end">${fmtData(ds[ds.length - 1])}</text>
      <text class="axis" x="${W - R}" y="${T + 8}" text-anchor="end">${fmtNum(max)}</text>
    </svg>
    <div class="chart-leg"><span class="l1">price (~3 years, weekly)</span><span class="l2">SMA-200</span></div>`;
}

function openModal(id) {
  const o = DATA?.horizontes[horizonte].oportunidades.find((x) => x.id === id);
  if (!o) return;
  const s = o.sinais || {};
  const e = o.estrategia;
  const c3 = o.cenarios?.fwd3m, c12 = o.cenarios?.fwd12m;
  const kv = (k, v) => `<div class="kv"><div class="k">${k}</div><div class="v">${v}</div></div>`;
  modalBody.innerHTML = `
    <div class="m-head"><h3>${esc(o.nome)}</h3>
      <span class="badge ${o.direcao}">${badgeTxt[o.direcao]}</span></div>
    <div class="m-sub">${esc(o.categoria)} · ${esc(o.unidade)} ·
      ${fmtNum(o.preco)} on ${fmtData(o.dataPreco)} · conviction
      ${o.direcao === 'neutro' ? '—' : Math.round(o.score) + '/100'}
      (${DATA.horizontes[horizonte].label.toLowerCase()})</div>
    ${bigChartSvg(o)}
    ${e ? `<div class="m-sec">Backtest — ${esc(e.nome)}</div><div class="kv-grid">
      ${kv('Win rate', e.winRate == null ? 'n/a' : fmtPct(e.winRate, 0, false))}
      ${kv('Trades', e.trades ?? '—')}
      ${kv('Strategy CAGR', fmtPct(e.cagr))}
      ${kv('CAGR buy & hold', fmtPct(e.cagrBuyHold))}
      ${kv('Sharpe OOS', fmtNum(e.sharpeOos))}
      ${kv('Walk-forward', e.walkForward || '—')}</div>` : ''}
    ${o.cenarios ? `<div class="m-sec">Analogous scenarios —
        ${o.cenarios.n} episodes since ${fmtData(o.cenarios.desde)}</div>
      <div class="kv-grid">
      ${c3 ? kv('3m · median', fmtPct(c3.mediana)) +
             kv('3m · favorable', fmtPct(c3.pctFavoravel, 0, false)) +
             kv('3m · Q1…Q3', `${fmtPct(c3.q1)} … ${fmtPct(c3.q3)}`) +
             kv('3m · worst/best', `${fmtPct(c3.pior)} / ${fmtPct(c3.melhor)}`) : ''}
      ${c12 ? kv('12m · median', fmtPct(c12.mediana)) +
              kv('12m · favorable', fmtPct(c12.pctFavoravel, 0, false)) +
              kv('12m · Q1…Q3', `${fmtPct(c12.q1)} … ${fmtPct(c12.q3)}`) +
              kv('12m · worst/best', `${fmtPct(c12.pior)} / ${fmtPct(c12.melhor)}`) : ''}
      </div>` : ''}
    ${o.alavancagem ? `<div class="m-sec">Max suggested leverage</div><div class="kv-grid">
      ${kv('Suggested', '≤ ' + fmtNum(o.alavancagem.sugerida) + 'x')}
      ${kv('Half-Kelly', fmtNum(o.alavancagem.kellyMeio) + 'x')}
      ${kv('Volatility cap', fmtNum(o.alavancagem.tetoVol) + 'x')}</div>` : ''}
    <div class="m-sec">Signals</div><div class="kv-grid">
      ${kv('1m return', fmtPct(s.ret1m))}${kv('3m return', fmtPct(s.ret3m))}
      ${kv('12m return', fmtPct(s.ret12m))}${kv('Momentum 12-1', fmtPct(s.mom12x1))}
      ${kv('vs SMA-200', fmtPct(s.distSma200))}${kv('Z-score 60d', fmtNum(s.z60))}
      ${kv('1y vol', fmtPct(s.vol1y, 0, false))}${kv('From peak', fmtPct(s.ddTopo))}</div>
    ${o.evidencias?.length ? `<div class="m-sec">Evidence</div>
      <ul class="m-evid">${o.evidencias.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>` : ''}
    <div class="row-actions" style="margin-top:18px">
      <button class="btn-raiox" data-mentor data-nome="${esc(o.nome)}">
        Oracle guidance on this asset</button>
    </div>`;
  if (modalEl.classList.contains('hidden')) _modalOrigem = _origemDoFoco();
  modalEl.classList.remove('hidden');
  $('modal-close').focus({ preventScroll: true });
  history.replaceState(null, '', '#a=' + id);
}

// Card inteiro abre o Raio-X. (#cards mora dentro de <details class="sec-fold">,
// então NÃO se pode filtrar por closest('details') — isso casava sempre.)
// Cliques em controles interativos DENTRO do card seguem o próprio caminho.
const _INTERATIVO = 'a, button, input, select, textarea, label, summary';
function _cardAlvo(e) {
  const ctl = e.target.closest(_INTERATIVO);
  if (ctl && els.cards.contains(ctl)) return null;
  const card = e.target.closest('.card[data-id]');
  return card && els.cards.contains(card) ? card : null;
}
els.cards.addEventListener('click', (e) => {
  const card = _cardAlvo(e);
  if (card) openModal(card.dataset.id);
});
els.cards.addEventListener('keydown', (e) => {
  if (e.key !== 'Enter' && e.key !== ' ') return;
  if (!e.target.matches('.card[data-id]')) return;
  e.preventDefault();
  openModal(e.target.dataset.id);
});

// ── Oracle (Gemini) ───────────────────────────────────────────────────
// The key is never committed to the repo. public/config.js ships an empty
// placeholder that the deploy pipeline may overwrite from a CI secret (a
// referrer- and API-restricted key). With no key, every Oracle entry point
// (execution plan, positions verdict, mentor chat) shows an honest offline
// state and makes NO network call. Long-term target: Firebase AI Logic +
// App Check, so no model key ever ships to the browser.
const GEMINI_KEY = (window.QL_CONFIG && window.QL_CONFIG.geminiKey) || '';
const GEMINI_URL = 'https://generativelanguage.googleapis.com/v1beta/'
  + 'models/gemini-2.5-flash:generateContent'; // key goes in a header, never the URL
const ORACULO_ONLINE = !!GEMINI_KEY;
const ORACULO_OFFLINE_MSG =
  'The Oracle is temporarily offline while it moves to a secure backend.';

/// Erro já traduzido para o usuário (nunca o JSON cru da API).
class OracleError extends Error {
  constructor(message, status = 0) { super(message); this.status = status; }
}
function mensagemErroOraculo(status) {
  if (status === 429) return 'The Oracle is busy — try again in a minute.';
  if (status >= 500) return 'The Oracle hit a temporary problem on its side — please try again in a moment.';
  return 'The Oracle is temporarily unavailable.'; // 400/401/402/403/404…
}
const msgErro = (e) => e instanceof OracleError ? e.message
  : 'The Oracle could not answer right now — please try again in a moment.';

async function geminiGenerate(body) {
  if (!ORACULO_ONLINE) throw new OracleError(ORACULO_OFFLINE_MSG);
  let r;
  try {
    r = await fetch(GEMINI_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': GEMINI_KEY },
      body: JSON.stringify(body),
    });
  } catch (_) {
    throw new OracleError('Could not reach the Oracle — check your connection and try again.');
  }
  const j = await r.json().catch(() => ({}));
  if (!r.ok) {
    console.warn('[oracle] HTTP', r.status, j.error?.status || '');
    throw new OracleError(mensagemErroOraculo(r.status), r.status);
  }
  const t = (j.candidates?.[0]?.content?.parts || [])
    .map((p) => p.text || '').join('');
  if (!t) throw new OracleError('The Oracle returned an empty answer — please try again.', r.status);
  return t;
}

const offlineHtml = () => `<div class="ai-offline">${icon('clock')}
  <p><b>${ORACULO_OFFLINE_MSG}</b> Everything else on the dashboard — ranking,
  radar, scoreboard and Copilot — keeps running on live data.</p></div>`;
const erroHtml = (e) => `<div class="ai-offline ai-erro">${icon('alert')}
  <p><b>${esc(msgErro(e))}</b></p></div>`;
const AI_SYSTEM =
  'You are the ORACLE, the QuantLab head trader giving EXECUTION ' +
  'instructions for eToro. Answer in English, lean markdown, IMPERATIVE ' +
  'and specific tone, in these sections: ' +
  '## Execution plan — today: numbered steps, ONE order per step: ' +
  '"Open eToro and search {TICKER} → tap BUY (or SELL) → amount ' +
  '${amount} → leverage {leverage} → Stop Loss at {stopLossPrice} → ' +
  'Take Profit at {takeProfitPrice} → confirm." Use exactly the values ' +
  'provided (valorRs is already the MARGIN to type; if leverage is X2+, ' +
  'mention the exposure exposicaoRs). Cross-check the radarDePico when ' +
  'present: if the order agrees with the radar, reinforce it; if the ' +
  'radar points against it, say to reduce size or wait. ' +
  '## After executing: follow-up routine (once a day, after the ' +
  'dashboard refresh) and the exit trigger of each position. ' +
  '## Plan B — if the market turns: what to do if a stop is hit ' +
  '(accept the planned loss, NEVER double down) and what would change ' +
  'the plan. ' +
  'NON-NEGOTIABLE RULES: use ONLY the numbers provided (never invent ' +
  'prices, times or news). If takeProfitPrice is null, write "no Take ' +
  'Profit — exit on the trigger" for that step (never write "null"). ' +
  'Honest TIMING: signals are from DAILY closes — instruct to execute ' +
  'today within the market hours of each asset (crypto: 24/7; indices and ' +
  'stocks: local exchange session; FX and futures: ~24h on weekdays), ' +
  'without promising intraday timing. If the user suggests day trading ' +
  'or "daily profit", explain in 1 sentence that lab signals are ' +
  'daily-cycle (close-based) and do not support intraday promises — the ' +
  'honest profitable routine is the daily review. Reserve the cash ' +
  'percentage provided and cite the real rate. Rounded percentages ' +
  '(77%, never 0.7657). Also mention the REAL system scoreboard when ' +
  'relevant and never promise above it. End with ONE risk warning ' +
  'line. ~350 words.';

const ORACULO_POS_SYSTEM =
  'You are the QuantLab ORACLE monitoring the OPEN eToro ' +
  'positions. For EACH position, give the verdict in bold — HOLD, ' +
  'CLOSE NOW or ADJUST STOP (with the new price) — followed by ONE line ' +
  'of reasoning based only on the data provided (dashboard status, ' +
  'current signal, P&L, stop/target). Then one line summarizing total ' +
  'risk. Do not invent numbers or news; quotes are from the daily close ' +
  'provided. English, markdown list, ~200 words, end with one risk ' +
  'warning line.';

// riscoSel é global (controles unificados); o Oráculo segue o horizonte
// ativo das abas — uma única fonte de verdade para toda a plataforma.

function chamarGemini(prompt, sys = AI_SYSTEM) {
  return geminiGenerate({
    system_instruction: { parts: [{ text: sys }] },
    contents: [{ role: 'user', parts: [{ text: prompt }] }],
    generationConfig: {
      temperature: 0.3,
      maxOutputTokens: 2000,
      thinkingConfig: { thinkingBudget: 0 },
    },
  });
}

const regrasPerfil = {
  conservador:
    'CONSERVATIVE PROFILE: recommend only ranking orders with ' +
    'accuracy >= 0.65; zero leverage; max 15% per asset; everything ' +
    'else in cash/fixed income (the real rate is in the data).',
  moderado:
    'MODERATE PROFILE: follow the ranking (accuracy >= 0.55); leverage ' +
    'exactly as provided in each order (X2 max, and only when the lab ' +
    'recommended it); max 25% per asset; keep a cash reserve.',
  agressivo:
    'AGGRESSIVE PROFILE: beyond the ranking, you may mention signals ' +
    'held back by the 55% cutoff as speculative positions of at most ' +
    '5% each, making the risk clear; leverage exactly as provided in ' +
    'each order; max 35% per asset.',
};

function aiPrompt() {
  const h = DATA.horizontes[horizonte];
  const plano = calcularOrdens(horizonte);
  const arred = (x, d = 2) => x == null ? null : +(+x).toFixed(d);
  // preços já formatados em pt-BR para a IA copiar sem mutilar
  const nivel = (x) => x == null ? null : fmtNum(x, x >= 100 ? 0 : 4);
  const ordens = plano.linhas.map((l) => ({
    nome: l.o.nome,
    tickerEtoro: l.o.etoro?.ticker ?? null,
    notaEtoro: l.o.etoro?.nota ?? null,
    acao: l.o.recomendacao.acao, // comprar | vender (short)
    categoria: l.o.categoria,
    valorRs: l.margem == null ? null : Math.round(l.margem),
    exposicaoRs: l.valor == null ? null : Math.round(l.valor),
    alavancagem: 'X' + l.lev,
    pesoPct: arred(l.peso * 100, 1),
    precoAtual: nivel(l.o.preco),
    stopLossPreco: nivel(l.stopPreco),
    takeProfitPreco: nivel(l.alvoPreco),
    assertividadePct: arred((l.o.recomendacao.assertividade || 0) * 100, 0),
    n: l.o.recomendacao.base,
    retornoEsperadoPct:
        arred((l.o.recomendacao.retornoEsperado || 0) * 100, 1),
    janela: l.o.recomendacao.janelaRetorno,
    gatilhoSaida: l.o.recomendacao.gatilho,
    radarDePico: l.o.radar
      ? { tipo: l.o.radar.tipo,
          probPct: Math.round((l.o.radar.prob || 0) * 100) }
      : null,
  }));
  const alertasRadar = (DATA.radarPicos || []).slice(0, 3).map((r) =>
    `${r.nome}: ${r.tipo.toUpperCase()} ${Math.round(r.prob * 100)}% (n=${r.n})`);
  return `${regrasPerfil[riscoSel]}
REQUESTED HORIZON: ${h.label} (${h.janela}).
USER CAPITAL: ${capital > 0 ? '$' + capital : 'not provided (use % of capital)'}.
SUGGESTED CASH/FIXED INCOME: ${Math.round(plano.caixaPct * 100)}% of capital.
MACRO (official data): ${JSON.stringify(DATA.macro)}
ORDERS APPROVED BY THE LAB (already sized — build the step-by-step
EXACTLY with these values): ${JSON.stringify(ordens)}
DO NOT TRADE (weak or held-back signal): ${plano.segurados.map((o) => o.nome).join(', ') || 'none'}.
PEAK RADAR ALERTS (technical reading; empirical probability of a
reversal in ~21 sessions): ${alertasRadar.join(' | ') || 'none'}.
REAL SYSTEM SCOREBOARD (measured performance of live-issued orders —
cite when relevant to calibrate expectations and NEVER promise more
than it shows): ${placarResumo()}
Build the execution plan now.`;
}

/// Resumo do Placar do sistema (track record REAL) para os contextos da IA:
/// o Oráculo aconselha sabendo a taxa de acerto MEDIDA, não só a prevista.
function placarResumo() {
  const p = DATA?.placar;
  if (!p || !p.totalSinais) return 'no signals logged yet';
  if (!p.totalFechados) {
    return `tracking started ${fmtData(p.desde)}: ${p.totalSinais} ` +
      'signals logged, none has completed its window yet (no real rate ' +
      'for now — do not promise accuracy beyond the predicted one)';
  }
  const partes = [];
  for (const [k, h] of Object.entries(p.porHorizonte || {})) {
    if (!h.nFechados) continue;
    partes.push(`${k}: real hit rate ${Math.round((h.hitRate || 0) * 100)}% ` +
      `across ${h.nFechados} closed (predicted was ` +
      `${Math.round((h.assertividadePrevista || 0) * 100)}%), avg return ` +
      `${((h.retornoMedio || 0) * 100).toFixed(1)}%`);
  }
  return `since ${fmtData(p.desde)}, ${p.totalFechados} of ${p.totalSinais} ` +
    `signals closed. ${partes.join(' · ')}`;
}

function mdParaHtml(md) {
  const linhas = esc(md).split(/\r?\n/);
  let html = '';
  let emLista = false;
  for (const l of linhas) {
    const t = l.trim();
    if (t.startsWith('## ')) {
      if (emLista) { html += '</ul>'; emLista = false; }
      html += `<h3>${t.slice(3)}</h3>`;
    } else if (t.startsWith('- ') || t.startsWith('* ')) {
      if (!emLista) { html += '<ul>'; emLista = true; }
      html += `<li>${t.slice(2)}</li>`;
    } else if (t) {
      if (emLista) { html += '</ul>'; emLista = false; }
      html += `<p>${t}</p>`;
    }
  }
  if (emLista) html += '</ul>';
  return html.replace(/\*\*([^*]+)\*\*/g, '<b>$1</b>');
}

const PERFIL_LABEL = { conservador: 'conservative', moderado: 'moderate', agressivo: 'aggressive' };
const perfilLabel = () => PERFIL_LABEL[riscoSel] || riscoSel;
/// "moderate · short term · $10,000" — o mesmo resumo no Oráculo e no chat.
const resumoSelecao = () =>
  `${perfilLabel()} · ${DATA.horizontes[horizonte].label.toLowerCase()}` +
  (capital > 0 ? ` · $${fmtNum(capital, 0)}` : '');

async function gerarIA() {
  if (!DATA) return;
  const out = $('ai-out');
  const btn = $('btn-ai');
  out.classList.remove('hidden');
  if (!ORACULO_ONLINE) { out.innerHTML = offlineHtml(); return; }
  out.innerHTML = '<div class="ai-loading">The Oracle is analyzing '
    + 'the lab numbers…</div>';
  btn.disabled = true;
  try {
    const texto = await chamarGemini(aiPrompt());
    out.innerHTML = mdParaHtml(texto) +
      `<div class="ai-meta">Oracle (Gemini) — generated from the dashboard
       data · ${esc(perfilLabel())} profile · ${esc(DATA.horizontes[horizonte].label.toLowerCase())}
       · not investment advice</div>`;
  } catch (e) {
    out.innerHTML = erroHtml(e);
  } finally {
    btn.disabled = false;
  }
}

/// Sincroniza o Oráculo com o estado global (horizonte, perfil, capital):
/// atualiza o contexto exibido e marca o plano anterior como desatualizado.
function sincronizarOraculo(marcarDesatualizado = true) {
  const ctx = $('ai-contexto');
  if (ctx && DATA) ctx.textContent = resumoSelecao();
  atualizarChatCtx();
  if (!marcarDesatualizado) return;
  for (const id of ['ai-out', 'oraculo-pos-out']) {
    const out = $(id);
    if (out && !out.classList.contains('hidden') &&
        !out.querySelector('.ai-stale, .ai-offline')) {
      out.insertAdjacentHTML('afterbegin',
        '<div class="ai-stale">The selection changed — generate again to sync.</div>');
    }
  }
}
$('btn-ai').onclick = gerarIA;

// ── radar de picos ────────────────────────────────────────────────────
// ── bola de cristal: partículas escrevem a previsão mais forte ────────
let _cristalRaf = 0, _cristalTxt = '', _cristalTick = null, _cristalW = 0;
// Ciclo de vida do loop: só roda com a bola NA TELA (IntersectionObserver)
// e com a aba visível; pausado, o tempo da animação congela e retoma igual.
let _cristalNaTela = true, _cristalObs = false;
function _cristalRodar() {
  // painel escondido (deslogado) também pausa — não depende só do
  // IntersectionObserver, que pode chegar atrasado ou nem existir
  const pode = !!_cristalTick && _cristalNaTela && !document.hidden &&
    !els.dash.classList.contains('hidden');
  if (pode && !_cristalRaf) _cristalRaf = requestAnimationFrame(_cristalTick);
  else if (!pode && _cristalRaf) { cancelAnimationFrame(_cristalRaf); _cristalRaf = 0; }
}
function _cristalParar() {
  if (_cristalRaf) cancelAnimationFrame(_cristalRaf);
  _cristalRaf = 0; _cristalTick = null; _cristalTxt = '';
}
function _cristalObservar(wrap) {
  if (_cristalObs) return;
  _cristalObs = true;
  if ('IntersectionObserver' in window) {
    new IntersectionObserver((es) => {
      _cristalNaTela = es[es.length - 1].isIntersecting;
      _cristalRodar();
    }).observe(wrap);
  }
  document.addEventListener('visibilitychange', _cristalRodar);
  // só a LARGURA re-amostra o texto (a barra de URL do celular muda a
  // altura da janela ao rolar — não pode reiniciar a revelação)
  const onResize = () => {
    const w = wrap.offsetWidth;
    if (DATA && w && w !== _cristalW) { _cristalTxt = ''; cristalRevelar(); }
  };
  if ('ResizeObserver' in window) new ResizeObserver(onResize).observe(wrap);
  else addEventListener('resize', onResize);
}
/// Canvas em resolução de tela (teto 2x); o desenho segue em px CSS.
function _cristalCanvas(cv, W, H) {
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr);
  const ctx = cv.getContext('2d');
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return ctx;
}
// ponteiro (mouse/dedo) para as partículas reagirem — coord. do canvas
const _ptr = { x: -9999, y: -9999, vx: 0, vy: 0 };
let _ptrOn = false;
function _cristalPointer() {
  if (_ptrOn) return;
  const wrap = $('cristal');
  if (!wrap) return;
  _ptrOn = true;
  const mv = (e) => {
    const r = wrap.getBoundingClientRect();
    const nx = e.clientX - r.left, ny = e.clientY - r.top;
    if (_ptr.x > -9000) { _ptr.vx = nx - _ptr.x; _ptr.vy = ny - _ptr.y; }
    _ptr.x = nx; _ptr.y = ny;
    wrap.classList.add('ativa'); // bola muda de cor também no toque
  };
  const off = () => {
    _ptr.x = _ptr.y = -9999; _ptr.vx = _ptr.vy = 0;
    wrap.classList.remove('ativa');
  };
  wrap.addEventListener('pointermove', mv);
  wrap.addEventListener('pointerdown', mv);
  wrap.addEventListener('pointerleave', off);
  wrap.addEventListener('pointerup', off);
  wrap.addEventListener('pointercancel', off);
}
function cristalRevelar() {
  const wrap = $('cristal');
  const cv = $('cristal-canvas');
  if (!wrap || !cv) return;
  const top = (DATA.radarPicos || [])[0];
  _cristalObservar(wrap);
  if (!top || matchMedia('(prefers-reduced-motion: reduce)').matches) {
    _cristalParar(); // sem pico (ou reduced motion): nenhum loop rodando
    wrap.classList.toggle('hidden', !top);
    if (top) { // versão estática acessível
      const W = wrap.offsetWidth, H = wrap.offsetHeight;
      _cristalW = W;
      const ctx = _cristalCanvas(cv, W, H);
      ctx.fillStyle = '#787cff';
      ctx.font = '700 34px "JetBrains Mono", monospace';
      ctx.textAlign = 'center';
      ctx.fillText(cristalTexto(top), W / 2, H / 2);
    }
    return;
  }
  wrap.classList.remove('hidden');
  const txt = cristalTexto(top);
  if (txt === _cristalTxt && _cristalTick) { _cristalRodar(); return; } // já é este texto
  _cristalParar();
  _cristalTxt = txt;

  const W = wrap.offsetWidth, H = wrap.offsetHeight;
  _cristalW = W;
  const ctx = _cristalCanvas(cv, W, H);
  // amostra o texto num canvas offscreen → pontos-alvo das partículas
  const off = document.createElement('canvas');
  off.width = W; off.height = H;
  const octx = off.getContext('2d');
  const fs = Math.min(46, Math.max(24, W / (txt.length * 0.72)));
  octx.font = `700 ${fs}px "JetBrains Mono", monospace`;
  octx.textAlign = 'center';
  octx.fillStyle = '#fff';
  octx.fillText(txt, W / 2, H * 0.42);
  const img = octx.getImageData(0, 0, W, H).data;
  const step = W > 700 ? 3 : 4;
  const alvo = [];
  for (let y = 0; y < H; y += step) {
    for (let x = 0; x < W; x += step) {
      if (img[(y * W + x) * 4 + 3] > 128) alvo.push([x, y]);
    }
  }
  const oX = W / 2, oY = H + 10; // boca da bola de cristal
  const ps = alvo.map(([tx, ty], i) => ({
    tx, ty,
    x: oX + (Math.random() - .5) * 30, y: oY + Math.random() * 20,
    d: (Math.hypot(tx - oX, ty - oY) / H) * 26 + Math.random() * 34,
    g: Math.random() > .45, f: Math.random() * 6.28,
    ox: 0, oy: 0, ovx: 0, ovy: 0,
  }));
  _cristalPointer();
  // FLUXO: partículas emergem da boca da bola e sobem até a frase, como se
  // ela a conjurasse. (spread horizontal ~ largura do texto)
  const spread = Math.min(W * 0.34, txt.length * fs * 0.30);
  const novoFluxo = () => ({
    x0: W / 2 + (Math.random() - .5) * 34,
    y0: H - 54 + Math.random() * 16,
    x1: W / 2 + (Math.random() - .5) * spread * 2,
    y1: H * 0.30 + Math.random() * H * 0.22,
    life: -Math.random() * 70, dur: 48 + Math.random() * 44,
    sz: Math.random() * 1.3 + .5, w: Math.random() * 6.28,
  });
  const fluxo = Array.from({ length: 66 }, novoFluxo);
  let t = 0;
  const tick = () => {
    t++;
    ctx.clearRect(0, 0, W, H);
    _ptr.vx *= 0.8; _ptr.vy *= 0.8; // a velocidade do ponteiro esvai entre frames
    // desenha o fluxo ANTES do texto (fica por baixo, mais sutil)
    for (const s of fluxo) {
      s.life++;
      if (s.life < 0) continue;
      if (s.life > s.dur) { Object.assign(s, novoFluxo()); continue; }
      const k = s.life / s.dur;
      const e = k * k * (3 - 2 * k); // smoothstep
      const x = s.x0 + (s.x1 - s.x0) * e + Math.sin(k * 7 + s.w) * 4;
      const y = s.y0 + (s.y1 - s.y0) * e;
      ctx.globalAlpha = Math.sin(k * Math.PI) * 0.42;
      ctx.fillStyle = '#787cff';
      ctx.fillRect(x, y, s.sz, s.sz);
    }
    ctx.globalAlpha = 1;
    for (const p of ps) {
      const k = Math.max(0, Math.min(1, (t - p.d) / 52));
      const e = 1 - Math.pow(1 - k, 3); // easeOutCubic
      let x = p.x + (p.tx - p.x) * e + (k >= 1 ? Math.sin(t / 22 + p.f) * .7 : 0);
      let y = p.y + (p.ty - p.y) * e + (k >= 1 ? Math.cos(t / 26 + p.f) * .7 : 0);
      // COLISÃO: o ponteiro BATE nas partículas — impulso proporcional à
      // velocidade do movimento (parado quase não mexe); voltam por mola
      // amortecida, com intensidade decrescente (não é um campo empurrando).
      const dx = x + p.ox - _ptr.x, dy = y + p.oy - _ptr.y;
      const dist = Math.hypot(dx, dy) || 1;
      if (dist < 66) {
        const n = 1 - dist / 66;
        const spd = Math.hypot(_ptr.vx, _ptr.vy);
        const imp = n * (spd * 0.55 + 0.35);
        p.ovx += (dx / dist) * imp + _ptr.vx * n * 0.4; // arrasta no sentido do golpe
        p.ovy += (dy / dist) * imp + _ptr.vy * n * 0.4;
      }
      p.ovx -= p.ox * 0.055; p.ovy -= p.oy * 0.055; // mola de volta à origem
      p.ovx *= 0.9; p.ovy *= 0.9;                   // atrito
      p.ox += p.ovx; p.oy += p.ovy;
      x += p.ox; y += p.oy;
      const shimmer = .8 + .2 * Math.sin(t / 16 + p.tx / 20);
      ctx.globalAlpha = (.3 + .7 * e) * shimmer;
      ctx.fillStyle = '#787cff'; // azul-roxo do Oráculo (cor única)
      ctx.fillRect(x, y, 1.9, 1.9);
    }
    ctx.globalAlpha = 1;
    _cristalRaf = requestAnimationFrame(tick);
  };
  _cristalTick = tick;
  _cristalRodar();
}
function cristalTexto(r) {
  const nome = r.ticker || r.nome;
  return `${r.tipo === 'topo' ? '▼' : '▲'} ${nome} · ${r.tipo === 'topo' ? 'TOP' : 'BOTTOM'} ${Math.round(r.prob * 100)}%`;
}
function renderRadar() {
  cristalRevelar();
  const list = $('radar-list');
  const radar = DATA.radarPicos || [];
  // largura atual de cada medidor: no refresh a barra anda do valor antigo
  const larguraAntes = {};
  list.querySelectorAll('.radar-row[data-id] .rr-fill').forEach((f) => {
    larguraAntes[f.closest('[data-id]').dataset.id] = f.style.width;
  });
  if (!radar.length) {
    list.innerHTML = `<div class="radar-vazio">No asset in a stretched
      state today — no peak candidate. The radar only speaks when the
      chart is at an extreme AND there are enough historical analogs.</div>`;
    return;
  }
  const html = radar.map((r) => {
    const topo = r.tipo === 'topo';
    const w0 = larguraAntes[r.id];
    return `<details class="radar-row" data-id="${esc(r.id)}">
      <summary>
        <span class="badge ${topo ? 'venda' : 'compra'}">
          ${icon(topo ? 'down' : 'up')} ${topo ? 'TOP' : 'BOTTOM'}</span>
        <span class="row-name">${esc(r.nome)}${r.ticker ? `<span class="tick">${esc(r.ticker)}</span>` : ''}</span>
        <span class="rr-meter"><span class="rr-fill ${r.tipo}" data-w="${(r.prob * 100).toFixed(0)}"${w0 ? ` style="width:${esc(w0)}"` : ''}></span>
          <span class="rr-pct" data-cu="${Math.round((r.prob||0)*100)}" data-cu-suf="%">${fmtPct(r.prob, 0, false)}</span></span>
        <span class="chev">${icon('chevron')}</span>
      </summary>
      <div class="row-body">
        <p class="rr-sub">${topo ? 'Stretched up — probability of a downward reversal'
          : 'Stretched down — probability of an upward reversal'}
          within ~21 sessions: <b>${fmtPct(r.prob, 0, false)}</b>
          (n=${r.n} · median of the following 21d: ${fmtPct(r.medianaFwd21)}).</p>
        <p class="rr-leituras">${r.leituras.map(esc).join(' · ')}</p>
        <div class="row-actions">
          <button class="btn-raiox" data-modal="${esc(r.id)}">${icon('chart')} Full X-ray</button>
        </div>
      </div>
    </details>`;
  }).join('') +
  `<div class="radar-nota">Empirical probability: across n episodes when the
   chart was in this state, the % shows how often the reversal came within
   ~21 sessions. 99% does not exist in markets — above 70% is already rare;
   treat it as a strong alert, not certainty.</div>`;
  renderEstavel(list, html);
  requestAnimationFrame(() => requestAnimationFrame(() => {
    list.querySelectorAll('.rr-fill').forEach((f) => {
      f.style.width = f.dataset.w + '%';
    });
  }));
}
$('radar-list').addEventListener('click', (e) => {
  const raiox = e.target.closest('[data-modal]');
  if (raiox) openModal(raiox.dataset.modal);
});

// ── copiloto: minhas posições (journal + monitor) ─────────────────────
// storage pode lançar (dados do site bloqueados) ou vir corrompido — nunca
// pode derrubar o módulo no meio da avaliação
const lerLista = (k) => {
  try { const v = JSON.parse(localStorage.getItem(k) || '[]'); return Array.isArray(v) ? v : []; }
  catch (_) { return []; }
};
let posicoes = lerLista('ql_pos');
let historico = lerLista('ql_hist');
const salvarCopiloto = () => {
  try {
    localStorage.setItem('ql_pos', JSON.stringify(posicoes));
    localStorage.setItem('ql_hist', JSON.stringify(historico));
  } catch (_) { /* storage indisponível: segue só em memória */ }
};

function opAtual(ativoId) {
  for (const h of Object.values(DATA?.horizontes || {})) {
    const o = h.oportunidades.find((x) => x.id === ativoId);
    if (o?.preco != null) return o;
  }
  return null;
}

function statusPos(p, op) {
  const atual = op?.preco;
  if (atual == null) return { txt: 'no quote', cls: 'flat', varr: null };
  const dir = p.dir === 'compra' ? 1 : -1;
  const varr = dir * (atual / p.entrada - 1);
  if (p.sl != null && (dir > 0 ? atual <= p.sl : atual >= p.sl)) {
    return { txt: 'STOP BREACHED — CLOSE', cls: 'down', ic: 'stop', varr };
  }
  if (p.tp != null && (dir > 0 ? atual >= p.tp : atual <= p.tp)) {
    return { txt: 'TARGET HIT — take profit', cls: 'up', ic: 'flag', varr };
  }
  if (op && ((p.dir === 'compra' && op.direcao === 'venda') ||
             (p.dir === 'venda' && op.direcao === 'compra'))) {
    return { txt: 'Signal turned against — close', cls: 'down', ic: 'alert', varr };
  }
  if (p.sl != null && p.entrada !== p.sl) {
    const dist = dir > 0 ? (atual - p.sl) / (p.entrada - p.sl)
                         : (p.sl - atual) / (p.sl - p.entrada);
    if (dist < 0.35) {
      return { txt: 'Near the stop', cls: 'flat', ic: 'alert', varr };
    }
  }
  return { txt: 'HOLD', cls: 'up', ic: 'check', varr };
}

const nivelFmt = (x) => x == null ? '—' : fmtNum(x, x >= 100 ? 0 : 4);

/// P&L e status de uma posição real do eToro (usa a cotação atual gravada).
function etoroStatus(p) {
  const cur = p.currentRate;
  if (cur == null || !p.openRate) {
    return { plPct: null, txt: 'no quote', cls: 'flat', ic: 'alert' };
  }
  const move = cur / p.openRate - 1;
  const plPct = (p.isBuy ? move : -move) * (p.leverage || 1);
  const dir = p.isBuy ? 1 : -1;
  if (p.stopLoss && (dir > 0 ? cur <= p.stopLoss : cur >= p.stopLoss)) {
    return { plPct, txt: 'STOP BREACHED — CLOSE', cls: 'down', ic: 'stop' };
  }
  if (p.takeProfit && (dir > 0 ? cur >= p.takeProfit : cur <= p.takeProfit)) {
    return { plPct, txt: 'TARGET HIT — take profit', cls: 'up', ic: 'flag' };
  }
  // perto do stop (dentro de 20% do caminho entrada→stop)
  if (p.stopLoss && p.openRate !== p.stopLoss) {
    const prog = dir > 0 ? (cur - p.stopLoss) / (p.openRate - p.stopLoss)
                         : (p.stopLoss - cur) / (p.stopLoss - p.openRate);
    if (prog < 0.2) return { plPct, txt: 'Near the stop', cls: 'flat', ic: 'alert' };
  }
  return { plPct, txt: 'HOLD', cls: 'up', ic: 'check' };
}

function renderEtoroPortfolio() {
  const box = $('etoro-portfolio');
  if (!box) return;
  const pf = etoroPortfolio;
  if (!pf || !(pf.posicoes || []).length) { box.innerHTML = ''; return; }
  const nivel = (x) => x == null ? '—' : fmtNum(x, x >= 100 ? 0 : 4);
  const quando = pf.atualizadoEm
    ? new Date(pf.atualizadoEm).toLocaleString('en-US',
        { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })
    : '';
  const totalPl = pf.posicoes.reduce((a, p) => {
    const s = etoroStatus(p);
    return a + (s.plPct != null && p.amount ? s.plPct * p.amount : 0);
  }, 0);
  const html = `
    <div class="etoro-head">
      <span class="etoro-tag">${icon('shield')} eToro · live account</span>
      <span class="etoro-when">${pf.posicoes.length} positions · open P&L
        <b class="${totalPl >= 0 ? 'pl-pos' : 'pl-neg'}">$${fmtNum(totalPl, 0)}</b>
        · synced ${quando}</span>
    </div>` +
    pf.posicoes.map((p, i) => {
      const s = etoroStatus(p);
      const plCls = s.plPct == null ? '' : (s.plPct >= 0 ? 'pl-pos' : 'pl-neg');
      // id estável da linha (o sync não traz positionId): mantém aberta no refresh
      const rid = `${p.instrumentID ?? p.nome ?? ''}|${p.openDate ?? ''}|${i}`;
      return `<details class="pos-row etoro" data-id="${esc(rid)}">
      <summary>
        <span class="badge ${p.isBuy ? 'compra' : 'venda'}">${p.isBuy ? '▲ LONG' : '▼ SHORT'}</span>
        <span class="row-name">${esc(p.nome || '—')}${p.leverage > 1 ? `<span class="tick">X${p.leverage}</span>` : ''}</span>
        <span class="pos-kv"><b class="${plCls}">${s.plPct == null ? '—' : fmtPct(s.plPct)}</b><span>P&L</span></span>
        <span class="st-chip ${s.cls}">${icon(s.ic)} ${s.txt}</span>
        <span class="chev">${icon('chevron')}</span>
      </summary>
      <div class="row-body">
        <p class="det">entry ${nivel(p.openRate)} → now ${nivel(p.currentRate)}
          ${p.amount ? ` · ${fmtNum(p.amount, 0)} invested` : ''} · leverage X${p.leverage || 1}
          ${p.stopLoss ? ` · SL ${nivel(p.stopLoss)}` : ' · no SL'}${p.takeProfit ? ` · TP ${nivel(p.takeProfit)}` : ' · no TP'}
          ${p.openDate ? ` · opened ${fmtData(String(p.openDate).slice(0, 10))}` : ''}</p>
        <div class="row-actions">
          <button class="btn-raiox" data-mentor data-nome="${esc(p.nome || '')}">Oracle guidance</button>
        </div>
      </div>
    </details>`;
    }).join('');
  renderEstavel(box, html);
}

function renderPosicoes() {
  if (!DATA) return;
  renderEtoroPortfolio();
  const list = $('pos-list');
  if (!posicoes.length) {
    list.innerHTML = `<div class="pos-vazio">No positions logged.
      Use "I executed on eToro" on a ranking order, or add below what is
      already open in your account — the Copilot tells you when to close.</div>`;
  } else {
    renderEstavel(list, posicoes.map((p) => {
      const op = opAtual(p.ativoId);
      const st = statusPos(p, op);
      const plPct = st.varr == null ? null : st.varr * p.lev;
      const plRs = plPct == null || !p.valor ? null : p.valor * plPct;
      const cls = plPct == null ? '' : (plPct >= 0 ? 'pl-pos' : 'pl-neg');
      return `<details class="pos-row" data-id="${esc(String(p.id))}">
        <summary>
          <span class="badge ${p.dir}">${p.dir === 'compra' ? '▲ LONG' : '▼ SHORT'}</span>
          <span class="row-name">${esc(p.nome)}${p.ticker ? `<span class="tick">${esc(p.ticker)}</span>` : ''}</span>
          <span class="pos-kv"><b class="${cls}">${plPct == null ? '—' : fmtPct(plPct)}</b>
            <span>P&L${p.lev > 1 ? ' (X' + p.lev + ')' : ''}</span></span>
          <span class="st-chip ${st.cls}">${icon(st.ic)} ${st.txt}</span>
          <span class="chev">${icon('chevron')}</span>
        </summary>
        <div class="row-body">
          <p class="det">entry ${nivelFmt(p.entrada)} → now ${nivelFmt(op?.preco)}
            ${p.valor ? ` · $${fmtNum(p.valor, 0)} invested` : ''}
            ${plRs != null ? ` · result <b class="${cls}">$${fmtNum(plRs, 0)}</b>` : ''}
            ${p.sl != null ? ` · SL ${nivelFmt(p.sl)}` : ''}${p.tp != null ? ` · TP ${nivelFmt(p.tp)}` : ''}
            · opened ${fmtData(p.abertaEm)}</p>
          <div class="row-actions">
            <button class="btn-close-pos" data-fechar="${p.id}">Close position (log it)</button>
            <button class="btn-raiox" data-mentor-pos="${p.id}">Oracle guidance</button>
            <button class="btn-raiox" data-modal="${esc(p.ativoId)}">${icon('chart')} Asset X-ray</button>
          </div>
        </div>
      </details>`;
    }).join(''));
  }
  const hist = $('pos-hist');
  if (!historico.length) { hist.innerHTML = ''; return; }
  const total = historico.reduce((a, h) => a + (h.resultadoRs || 0), 0);
  const acertos = historico.filter((h) => (h.resultadoPct || 0) > 0).length;
  hist.innerHTML = `<div class="placar">${icon('book')} History: ${historico.length}
    closed · ${Math.round(acertos / historico.length * 100)}% wins ·
    cumulative result $${fmtNum(total, 0)}</div>` +
    historico.slice(-8).reverse().map((h) => `<div class="h-row">
      ${esc(h.nome)} (${h.dir === 'compra' ? 'long' : 'short'}) ·
      ${fmtPct(h.resultadoPct)}${h.resultadoRs != null ? ` · $${fmtNum(h.resultadoRs, 0)}` : ''}
      · closed ${fmtData(h.fechadaEm)}</div>`).join('');
}

function registrarExecucao(id) {
  const l = calcularOrdens(horizonte).linhas.find((x) => x.o.id === id);
  if (!l) return;
  posicoes.push({
    id: Date.now(), ativoId: l.o.id, nome: l.o.nome,
    ticker: l.o.etoro?.ticker || null,
    dir: l.o.recomendacao.acao === 'comprar' ? 'compra' : 'venda',
    entrada: l.o.preco, valor: l.margem, lev: l.lev,
    sl: l.stopPreco, tp: l.alvoPreco, abertaEm: DATA.ultimaObservacao,
  });
  salvarCopiloto();
  renderPosicoes();
  toast('Position logged in the Copilot — the dashboard tells you when to close.');
}

$('pos-list').addEventListener('click', (e) => {
  const raiox = e.target.closest('[data-modal]');
  if (raiox) { openModal(raiox.dataset.modal); return; }
  const mp = e.target.closest('[data-mentor-pos]');
  if (mp) {
    const p = posicoes.find((x) => x.id === +mp.dataset.mentorPos);
    if (p) {
      abrirMentor(`I have a ${p.dir === 'compra' ? 'BUY' : 'SELL'} position ` +
        `in ${p.nome} (entry ${p.entrada}). Should I close, hold or ` +
        'adjust the stop now? Explain as a mentor.');
    }
    return;
  }
  const b = e.target.closest('[data-fechar]');
  if (!b) return;
  const p = posicoes.find((x) => x.id === +b.dataset.fechar);
  if (!p) return;
  const op = opAtual(p.ativoId);
  const st = statusPos(p, op);
  const plPct = st.varr == null ? null : st.varr * p.lev;
  historico.push({
    ...p, fechadaEm: DATA.ultimaObservacao, saida: op?.preco ?? null,
    resultadoPct: plPct,
    resultadoRs: plPct != null && p.valor ? p.valor * plPct : null,
  });
  posicoes = posicoes.filter((x) => x.id !== p.id);
  salvarCopiloto();
  renderPosicoes();
});

function preencherFormAtivos() {
  const vistos = new Set();
  const opts = [];
  for (const h of Object.values(DATA.horizontes)) {
    for (const o of h.oportunidades) {
      if (vistos.has(o.id)) continue;
      vistos.add(o.id);
      opts.push(`<option value="${esc(o.id)}">${esc(o.nome)}${o.etoro?.ticker ? ' · ' + esc(o.etoro.ticker) : ''}</option>`);
    }
  }
  $('pf-ativo').innerHTML = opts.join('');
}

$('pf-add').onclick = () => {
  const id = $('pf-ativo').value;
  const op = opAtual(id);
  const entrada = +$('pf-entrada').value;
  if (!op || !(entrada > 0)) { toast('Enter the entry price.'); return; }
  posicoes.push({
    id: Date.now(), ativoId: id, nome: op.nome,
    ticker: op.etoro?.ticker || null, dir: $('pf-dir').value,
    entrada, valor: +$('pf-valor').value || null, lev: +$('pf-lev').value,
    sl: null, tp: null, abertaEm: DATA.ultimaObservacao,
  });
  salvarCopiloto();
  renderPosicoes();
  toast('Position added to the Copilot.');
};

async function oraculoPosicoes() {
  if (!DATA) return;
  const out = $('oraculo-pos-out');
  const btn = $('btn-oraculo-pos');
  if (!ORACULO_ONLINE) {
    out.classList.remove('hidden');
    out.innerHTML = offlineHtml();
    return;
  }
  if (!posicoes.length) {
    toast('No positions logged yet — use "I executed on eToro" in the ranking.');
    return;
  }
  out.classList.remove('hidden');
  out.innerHTML =
    '<div class="ai-loading">The Oracle is reviewing your positions…</div>';
  btn.disabled = true;
  try {
    const ctx = posicoes.map((p) => {
      const op = opAtual(p.ativoId);
      const st = statusPos(p, op);
      return {
        ativo: p.nome, ticker: p.ticker, direcao: p.dir,
        precoEntrada: p.entrada, precoAtual: op?.preco ?? null,
        alavancagem: 'X' + p.lev, valorInvestidoRs: p.valor,
        plPct: st.varr == null ? null : +(st.varr * p.lev * 100).toFixed(1),
        stopLoss: p.sl, takeProfit: p.tp, statusPainel: st.txt,
        sinalAtualDoLaboratorio: op ? {
          direcao: op.direcao,
          acao: op.recomendacao?.acao,
          assertividadePct:
            Math.round((op.recomendacao?.assertividade || 0) * 100),
          gatilho: op.recomendacao?.gatilho,
          radarDePico: op.radar ? {
            tipo: op.radar.tipo,
            probPct: Math.round((op.radar.prob || 0) * 100),
          } : null,
        } : null,
      };
    });
    const texto = await chamarGemini(
      `OPEN POSITIONS (daily-close quotes from ${DATA.ultimaObservacao}): ${JSON.stringify(ctx)}
MACRO: ${JSON.stringify(DATA.macro)}
Give the verdict for each position now.`, ORACULO_POS_SYSTEM);
    out.innerHTML = mdParaHtml(texto) +
      '<div class="ai-meta">Oracle (Gemini) · daily-close quotes · not investment advice</div>';
  } catch (e) {
    out.innerHTML = erroHtml(e);
  } finally {
    btn.disabled = false;
  }
}
$('btn-oraculo-pos').onclick = oraculoPosicoes;

// ── mentor: chat do Oráculo (ao vivo, sincronizado com o painel) ──────
const ORACULO_MENTOR_SYSTEM =
  'You are the ORACLE, the QuantLab investing mentor, talking to an ' +
  'eToro account holder. Dual role: EXPLAIN like a teacher (why the ' +
  'numbers say what they say) and GUIDE with concrete action ' +
  '(buy/sell/hold/close/wait, with amounts, stop and trigger when they ' +
  'exist in the context). RULES: use ONLY the data in the CONTEXT block ' +
  '(never invent prices, news or events); quotes are from the daily ' +
  'close indicated — when the decision depends on the current price, ' +
  'tell them to check the live price on eToro before executing; if ' +
  'asked about an asset outside the context, say the lab does not cover ' +
  'it yet; signals are daily-cycle (no day trading); English, direct ' +
  'and didactic tone, at MOST ~180 words, light markdown (bold and ' +
  'short lists). Always close with a line starting with "Action:" and, ' +
  'when discussing an open position, give the verdict HOLD / CLOSE / ' +
  'ADJUST STOP in bold. Never promise returns.';

function contextoMentor() {
  const plano = calcularOrdens(horizonte);
  const ordens = plano.linhas.slice(0, 6).map((l) => ({
    ativo: l.o.nome, ticker: l.o.etoro?.ticker ?? null,
    acao: l.o.recomendacao.acao,
    assertividadePct: Math.round((l.o.recomendacao.assertividade || 0) * 100),
    investirRs: l.margem == null ? null : Math.round(l.margem),
    alavancagem: 'X' + l.lev,
    stopLoss: l.stopPreco, takeProfit: l.alvoPreco,
    gatilho: l.o.recomendacao.gatilho,
    radar: l.o.radar ? l.o.radar.tipo + ' ' +
      Math.round((l.o.radar.prob || 0) * 100) + '%' : null,
  }));
  const radar = (DATA.radarPicos || []).slice(0, 4).map((r) =>
    `${r.nome}: ${r.tipo} ${Math.round(r.prob * 100)}% (n=${r.n})`);
  const pos = posicoes.map((p) => {
    const op = opAtual(p.ativoId);
    const st = statusPos(p, op);
    return {
      ativo: p.nome, direcao: p.dir, entrada: p.entrada,
      atual: op?.preco ?? null,
      plPct: st.varr == null ? null : +(st.varr * p.lev * 100).toFixed(1),
      alavancagem: 'X' + p.lev, stopLoss: p.sl, takeProfit: p.tp,
      statusPainel: st.txt,
      sinalAtual: op?.recomendacao?.acao ?? null,
    };
  });
  const posEtoro = (etoroPortfolio?.posicoes || []).map((p) => {
    const s = etoroStatus(p);
    return {
      ativo: p.nome, direcao: p.isBuy ? 'compra' : 'venda',
      entrada: p.openRate, atual: p.currentRate,
      alavancagem: 'X' + (p.leverage || 1),
      stopLoss: p.stopLoss, takeProfit: p.takeProfit, valor: p.amount,
      plPct: s.plPct == null ? null : +(s.plPct * 100).toFixed(1),
      statusPainel: s.txt,
    };
  });
  return `CURRENT CONTEXT (daily-close quotes from ${DATA.ultimaObservacao}):
${JSON.stringify({
    selecao: {
      perfil: riscoSel,
      horizonte: DATA.horizontes[horizonte].label,
      capitalRs: capital > 0 ? capital : null,
      caixaSugeridoPct: Math.round(plano.caixaPct * 100),
    },
    macro: DATA.macro,
    ordensAprovadas: ordens,
    naoOperar: plano.segurados.map((o) => o.nome),
    radarDePicos: radar,
    posicoesReaisNoEtoro: posEtoro,
    posicoesManuais: pos,
    placarRealDoSistema: placarResumo(),
  })}`;
}

const chatHist = [];

function atualizarChatCtx() {
  const el = $('chat-ctx');
  if (!el || !DATA) return;
  el.textContent = `${resumoSelecao()} · data from ${fmtData(DATA.ultimaObservacao)}`;
}

function chatMsg(role, html) {
  const box = $('chat-msgs');
  const div = document.createElement('div');
  div.className = 'msg ' + role;
  div.innerHTML = html;
  box.appendChild(div);
  box.scrollTop = box.scrollHeight;
  return div;
}

async function mentorPerguntar(texto) {
  if (!DATA || !texto.trim()) return;
  if (!ORACULO_ONLINE) return; // offline: o painel já mostra o aviso; zero rede
  chatMsg('user', esc(texto));
  const load = chatMsg('model', 'Reading the dashboard…');
  load.classList.add('loading');
  $('chat-send').disabled = true;
  try {
    const contents = [
      { role: 'user', parts: [{ text: contextoMentor() }] },
      { role: 'model', parts: [{ text: 'Context received.' }] },
      ...chatHist.slice(-8).map((m) => ({
        role: m.role, parts: [{ text: m.text }],
      })),
      { role: 'user', parts: [{ text: texto }] },
    ];
    const t = await geminiGenerate({
      system_instruction: { parts: [{ text: ORACULO_MENTOR_SYSTEM }] },
      contents,
      generationConfig: {
        temperature: 0.35,
        maxOutputTokens: 1200,
        thinkingConfig: { thinkingBudget: 0 },
      },
    });
    load.classList.remove('loading');
    load.innerHTML = mdParaHtml(t);
    chatHist.push({ role: 'user', text: texto }, { role: 'model', text: t });
    if (chatHist.length > 12) chatHist.splice(0, chatHist.length - 12);
  } catch (e) {
    load.classList.remove('loading');
    load.innerHTML = `<b>${esc(msgErro(e))}</b>`;
  } finally {
    $('chat-send').disabled = false;
    $('chat-msgs').scrollTop = $('chat-msgs').scrollHeight;
  }
}

// Oráculo offline: o chat abre com um aviso honesto e a entrada desativada
// (a seção continua visível; nada chama a rede).
if (!ORACULO_ONLINE) {
  $('chat-msgs').innerHTML = `<div class="msg model ai-offline-msg">
    <b>${ORACULO_OFFLINE_MSG}</b> The ranking, radar, scoreboard and Copilot
    keep running on live data in the meantime.</div>`;
  $('chat-inp').disabled = true;
  $('chat-inp').placeholder = 'The Oracle is offline';
  $('chat-send').disabled = true;
  for (const id of ['btn-ai', 'btn-oraculo-pos']) {
    $(id).dataset.offline = '';
    $(id).title = ORACULO_OFFLINE_MSG;
  }
}

// o chat abre pelo FAB ou por botões de mentor (modal/Copiloto): o foco
// volta para quem abriu, se ainda estiver na tela; senão, para o FAB
let _chatOrigem = null;
function abrirChat() {
  const ativo = document.activeElement;
  _chatOrigem = ativo && ativo !== document.body ? ativo : null;
  $('chat-panel').classList.remove('hidden');
  $('fab-oraculo').classList.add('hidden');
  atualizarChatCtx();
  (ORACULO_ONLINE ? $('chat-inp') : $('chat-close')).focus();
}
function fecharChat() {
  $('chat-panel').classList.add('hidden');
  if (!$('dash').classList.contains('hidden')) {
    $('fab-oraculo').classList.remove('hidden');
    const volta = _chatOrigem && _chatOrigem.isConnected &&
      _chatOrigem.offsetParent !== null ? _chatOrigem : $('fab-oraculo');
    volta.focus();
  }
  _chatOrigem = null;
}
function abrirMentor(pergunta) {
  abrirChat();
  if (pergunta) mentorPerguntar(pergunta);
}
$('fab-oraculo').onclick = abrirChat;
$('chat-close').onclick = fecharChat;
const enviarChat = () => {
  const inp = $('chat-inp');
  const t = inp.value.trim();
  if (!t) return;
  inp.value = '';
  mentorPerguntar(t);
};
$('chat-send').onclick = enviarChat;
$('chat-inp').addEventListener('keydown', (e) => {
  if (e.key === 'Enter') enviarChat();
});
function ligarBotaoMentor(container) {
  container.addEventListener('click', (e) => {
    const m = e.target.closest('[data-mentor]');
    if (m) {
      abrirMentor(`What should I do with ${m.dataset.nome} now? ` +
        'Explain as a mentor and give the concrete action.');
    }
  });
}
ligarBotaoMentor($('modal-body'));
ligarBotaoMentor($('etoro-portfolio'));

// ── PWA ───────────────────────────────────────────────────────────────
if ('serviceWorker' in navigator && location.protocol === 'https:') {
  navigator.serviceWorker.register('/sw.js').catch(() => {});
}

// (contadores do hero: script inline no index.html — não dependem do
// Firebase carregar e respeitam prefers-reduced-motion)
