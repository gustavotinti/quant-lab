// Runtime config for the dashboard. Secrets are NEVER committed: this file ships
// with empty values, and the deploy pipeline may overwrite it from a GitHub secret.
// With no key, the Oracle stays in an honest offline state and makes no network calls.
window.QL_CONFIG = window.QL_CONFIG || { geminiKey: '' };
