{{flutter_js}}
{{flutter_build_config}}

// Custom bootstrap: no serviceWorkerSettings. Flutter's service worker is
// deprecated, and with a site-wide worker already registered at "/" the
// loader would wait its full 4s timeout before downloading the engine.
// Failures are reported to index.html, which swaps the splash for a
// friendly message instead of spinning forever. That covers both a failed
// engine start (inside onEntrypointLoaded) and a failed download of
// main.dart.js (network error, 404, CSP), which rejects load() itself
// before onEntrypointLoaded ever runs.
const reportBootFailure = (err) => {
  window.__qlBootFail && window.__qlBootFail(err);
};

_flutter.loader
  .load({
    onEntrypointLoaded: async (engineInitializer) => {
      try {
        const appRunner = await engineInitializer.initializeEngine();
        await appRunner.runApp();
      } catch (err) {
        reportBootFailure(err);
      }
    },
  })
  .catch(reportBootFailure);
