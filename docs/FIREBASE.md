# Firebase — projeto `quantlab-lde`

Criado em 04/07/2026, conta `gustavo.a.tinti3@gmail.com`. Separado do
Desafio Pago (`desafio-app-b8665`) de propósito — nada se mistura.

- Console: https://console.firebase.google.com/project/quantlab-lde/overview
- **Hosting no ar: https://quantlab-lde.web.app** (landing + relatório do dia
  em `/relatorio.txt`)
- Firestore: banco `(default)` criado (nam5/us-central), regras **fechadas**
  (`firestore.rules` — todo acesso de cliente negado até o app Flutter
  definir o espelho público)
- App Web registrado (config abaixo é pública por natureza — a segurança
  vem das regras, não do sigilo da config):

```json
{
  "projectId": "quantlab-lde",
  "appId": "1:1025412444243:web:e1fcf413f6144e524a96a6",
  "storageBucket": "quantlab-lde.firebasestorage.app",
  "apiKey": "AIzaSyA1EcBYGb5sdH9KEqfmDFaWQrUQGSyO7fk",
  "authDomain": "quantlab-lde.firebaseapp.com",
  "messagingSenderId": "1025412444243"
}
```

## Deploy do site/dashboard

```bash
# da raiz do repo — gera dashboard.json + relatório e sobe o site
dart run lab_cli:lab update    # dados frescos
dart run lab_cli:lab publish   # public/data/dashboard.json + relatorio.txt
firebase deploy --only hosting -P quantlab-lde

# regras do Firestore
firebase deploy --only firestore -P quantlab-lde
```

## Dashboard web (public/)

SPA vanilla (index.html + styles.css + app.js) com Firebase Auth Google
(SDK modular v10 via CDN). O painel (oportunidades LONG/SHORT com % de
eficácia, macro, hipóteses) só aparece logado; os dados vêm de
`/data/dashboard.json` gerado pelo `lab publish`. Obs.: o JSON em si é
público no Hosting — o login é porta de UX, não de segurança (nada ali é
sensível). Gate de verdade virá com Firestore + regras.

## ⚠️ Ativar o login Google (1 minuto, manual)

A API identitytoolkit já foi habilitada via REST, mas o provedor Google
exige um OAuth client que SÓ o console cria automaticamente:

1. https://console.firebase.google.com/project/quantlab-lde/authentication
2. "Começar" (se aparecer) → aba **Sign-in method** → **Google** →
   **Ativar** → salvar (e-mail de suporte: gustavo.a.tinti3@gmail.com).

Sem isso o botão de login mostra o aviso "ainda não ativado no console".

## Consultor IA (Gemini, grátis)

O dashboard chama o **Gemini Developer API** (`gemini-2.5-flash`,
free tier — projeto sem billing = custo zero garantido) direto do
navegador. Diferente da `apiKey` do Firebase (um identificador público,
protegido pelas regras), **uma chave do Gemini é um segredo**: quem a
copia consome a cota em nome do projeto. Uma chave exposta no código-fonte
ou num build público deve ser considerada comprometida e revogada
(console GCP → APIs e serviços → Credenciais).

Configuração atual:

- **Web:** nenhuma chave é commitada. `public/config.js` vai para o repo
  com `geminiKey: ''`; sem chave, o Oráculo fica num estado "offline"
  honesto e não faz chamadas. Opcionalmente, o deploy
  (`.github/workflows/atualizar.yml`) injeta a chave a partir do secret
  `GEMINI_WEB_KEY` do repositório: se o secret existir, o passo reescreve
  `public/config.js` só no runner, antes do `firebase deploy` (a chave
  nunca é impressa no log nem commitada). A chave injetada acaba no
  `config.js` servido publicamente, então precisa de restrição por
  serviço (`generativelanguage.googleapis.com`) e por referrer
  (`quantlab-lde.web.app`, `quantlab-lde.firebaseapp.com`) — isso limita o
  abuso, mas não o impede.
- **Android:** a chave entra no build com
  `--dart-define=GEMINI_KEY=...` (nunca no código). Valores de
  `dart-define` são compilados no binário e extraíveis do APK — é uma
  solução provisória; restrinja a chave ao pacote Android + SHA-1. No
  build web do Flutter a chave é sempre descartada em tempo de compilação.
- **Alvo recomendado:** Firebase AI Logic (`firebase/ai` no site,
  `firebase_ai` no Flutter) com App Check — funciona no plano Spark e a
  chave nunca chega ao cliente. O onboarding do AI Logic exige o fluxo do
  console (por API retornou 403).

O prompt injeta SOMENTE os dados do `dashboard.json` (macro + ranking do
horizonte escolhido) + regras do perfil de risco; o sistema exige que a
IA não invente números e formate assertividade como %.

## Automação (GitHub Actions — sem Blaze, custo zero)

`.github/workflows/atualizar.yml`: cron a cada 2h + workflow_dispatch.
Passos: setup Dart → `lab update` + `lab publish` → deploy do Hosting
com a service account `gh-deploy@quantlab-lde.iam.gserviceaccount.com`
(papéis: Firebase Hosting Admin + Firebase Viewer; chave JSON no secret
`FIREBASE_SERVICE_ACCOUNT` do repositório — criada e selada via API).
Rotação da chave: IAM → Service Accounts → gh-deploy → Keys (revogar) e
regravar o secret. O front faz polling do dashboard.json a cada 5 min.
O plano free do Actions (repo privado: 2.000 min/mês) comporta ~12
execuções/dia de ~4 min.

## Pendências da Fase 3

- **Cloud Function agendada** (cron diário: update → engines → publish no
  Hosting/Firestore): exige plano **Blaze** (cartão no console — manual).
  Obs.: `initializeAuth` do Identity Platform também pede billing.
- Espelho público no Firestore (`opportunities`, `hypotheses`) com regras
  `read` só para autenticados — aí o gate vira de verdade.
