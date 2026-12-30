/**
 * Bridge contract between Flutter WebView (EditorScreen) and the editor bundle.
 * Compatible with future CodeMirror 6 EditorView replacement.
 */
(function () {
  function postToHost(type, payload) {
    const message = JSON.stringify({ type, payload, ts: Date.now() });
    if (window.PluseHost && typeof window.PluseHost.postMessage === "function") {
      window.PluseHost.postMessage(message);
    }
  }

  window.PluseEditor = window.PluseEditor || {
    insert(text) {
      if (typeof window.__pluseInsert === "function") {
        window.__pluseInsert(text);
        postToHost("insert", { length: text.length });
      }
    },
    setDocument(path, content, options = {}) {
      if (typeof window.__pluseSetDocument === "function") {
        window.__pluseSetDocument(path, content, options);
      }
    },
    openFile(path) {
      if (typeof window.__pluseOpenFile === "function") {
        return window.__pluseOpenFile(path);
      }
      return false;
    },
    getDocument() {
      if (typeof window.__pluseGetDocument === "function") {
        return window.__pluseGetDocument();
      }
      return null;
    },
    exportProject() {
      if (typeof window.__pluseExportProject === "function") {
        return window.__pluseExportProject();
      }
      return null;
    },
    notifyHost: postToHost,
  };
})();
