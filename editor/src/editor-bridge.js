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
    listWorkspace() {
      return typeof window.__pluseListWorkspace === "function" ? window.__pluseListWorkspace() : null;
    },
    createFile(path, content) {
      return typeof window.__pluseCreateFile === "function" ? window.__pluseCreateFile(path, content) : null;
    },
    createFolder(path) {
      return typeof window.__pluseCreateFolder === "function" ? window.__pluseCreateFolder(path) : null;
    },
    deletePath(path, force = false) {
      return typeof window.__pluseDeletePath === "function" ? window.__pluseDeletePath(path, force) : null;
    },
    renamePath(oldPath, newPath, force = false) {
      return typeof window.__pluseRenamePath === "function" ? window.__pluseRenamePath(oldPath, newPath, force) : null;
    },
    duplicatePath(sourcePath, destinationPath) {
      return typeof window.__pluseDuplicatePath === "function"
        ? window.__pluseDuplicatePath(sourcePath, destinationPath)
        : null;
    },
    replaceWorkspace(files, folders = []) {
      return typeof window.__pluseReplaceWorkspace === "function"
        ? window.__pluseReplaceWorkspace(files, folders)
        : null;
    },
    mergeWorkspace(files, folders = []) {
      return typeof window.__pluseMergeWorkspace === "function"
        ? window.__pluseMergeWorkspace(files, folders)
        : null;
    },
    resetWorkspace() {
      return typeof window.__pluseResetWorkspace === "function"
        ? window.__pluseResetWorkspace()
        : null;
    },
    listProjects() {
      return typeof window.__pluseListProjects === "function" ? window.__pluseListProjects() : null;
    },
    createProject(name) {
      return typeof window.__pluseCreateProject === "function" ? window.__pluseCreateProject(name) : null;
    },
    switchProject(id) {
      return typeof window.__pluseSwitchProject === "function" ? window.__pluseSwitchProject(id) : null;
    },
    renameProject(id, name) {
      return typeof window.__pluseRenameProject === "function" ? window.__pluseRenameProject(id, name) : null;
    },
    deleteProject(id) {
      return typeof window.__pluseDeleteProject === "function" ? window.__pluseDeleteProject(id) : null;
    },
    notifyHost: postToHost,
  };
})();
