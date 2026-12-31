/**
 * Pluse Studio · CodeMirror 6 controller for the WebView editor.
 *
 * Replaces the fragile textarea + overlay-highlight + manual-gutter sync with
 * a single source of truth: CodeMirror's own EditorState/EditorView. The active
 * line, line numbers, cursor, selection, wrapping and IME all come from the
 * same state, so the gutter / highlight / status line can never drift apart.
 *
 * Wrapped as an IIFE bundle exposing window.PluseCM = { create }.
 */
import { EditorState, Compartment, StateField, StateEffect, RangeSet, Prec } from "@codemirror/state";
import {
  EditorView,
  keymap,
  lineNumbers,
  highlightActiveLine,
  highlightActiveLineGutter,
  Decoration,
  GutterMarker,
  gutterLineClass,
} from "@codemirror/view";
import {
  defaultKeymap,
  history,
  historyKeymap,
  undo,
  redo,
  undoDepth,
  redoDepth,
  indentMore,
  indentLess,
  copyLineDown,
  deleteLine as cmDeleteLine,
  moveLineUp,
  moveLineDown,
} from "@codemirror/commands";
import { StreamLanguage, HighlightStyle, syntaxHighlighting, indentUnit } from "@codemirror/language";
import { lua } from "@codemirror/legacy-modes/mode/lua";
import { json } from "@codemirror/lang-json";
import { markdown } from "@codemirror/lang-markdown";
import { tags } from "@lezer/highlight";

// Extra legacy-mode styles mapped to Lezer highlight tags so Lua tokens get
// distinct colors (control vs declaration vs operator vs boolean vs LÖVE API).
const pluseTokenTable = {
  pluseControl: tags.controlKeyword,
  pluseOp: tags.operatorKeyword,
  pluseDecl: tags.definitionKeyword,
  pluseBool: tags.bool,
  pluseSelf: tags.self,
  pluseLove: tags.propertyName,
};

const LUA_CONTROL = new Set([
  "if", "then", "else", "elseif", "end", "for", "in", "while", "do", "repeat", "until", "break", "return",
]);
const LUA_OPERATOR_KW = new Set(["and", "or", "not"]);
const LUA_BOOL = new Set(["true", "false", "nil"]);

const luaMode = {
  ...lua,
  tokenTable: pluseTokenTable,
  token(stream, state) {
    const style = lua.token(stream, state);
    const word = stream.current();
    if (style === "keyword") {
      if (LUA_CONTROL.has(word)) return "pluseControl";
      if (LUA_OPERATOR_KW.has(word)) return "pluseOp";
      if (LUA_BOOL.has(word)) return "pluseBool";
      if (word === "local" || word === "function") return "pluseDecl";
      return style;
    }
    if (style !== "variable") return style;
    const isCall = /^\s*\(/.test(stream.string.slice(stream.pos));
    // Keep LÖVE API members, self and function calls visually distinct.
    if (word === "self" || word.startsWith("self.")) return "pluseSelf";
    if (word.startsWith("love.") || word === "love") return "pluseLove";
    if (isCall) return "function";
    return style;
  },
};
const luaLanguage = StreamLanguage.define(luaMode);

const tokyoHighlight = HighlightStyle.define([
  { tag: tags.controlKeyword, color: "var(--purple)", fontWeight: "700" },
  { tag: tags.definitionKeyword, color: "var(--magenta)", fontWeight: "700" },
  { tag: tags.moduleKeyword, color: "var(--cyan)", fontWeight: "700" },
  { tag: tags.operatorKeyword, color: "var(--magenta)", fontWeight: "600" },
  { tag: tags.keyword, color: "var(--purple)", fontWeight: "700" },
  { tag: tags.self, color: "var(--magenta)", fontWeight: "700" },
  { tag: [tags.bool, tags.null], color: "var(--orange)", fontWeight: "700" },
  { tag: [tags.number, tags.integer, tags.float], color: "var(--orange)", fontWeight: "600" },
  { tag: [tags.string, tags.regexp], color: "var(--green)" },
  { tag: tags.special(tags.string), color: "var(--yellow)" },
  { tag: [tags.comment, tags.lineComment, tags.blockComment], color: "var(--comment)", fontStyle: "italic" },
  { tag: [tags.constant(tags.variableName), tags.standard(tags.variableName)], color: "var(--cyan)" },
  { tag: [tags.function, tags.function(tags.variableName), tags.function(tags.propertyName)], color: "var(--blue)", fontWeight: "650" },
  { tag: [tags.definition(tags.variableName), tags.attributeName], color: "var(--teal)" },
  { tag: tags.propertyName, color: "var(--love-api)", fontWeight: "600" },
  { tag: [tags.typeName, tags.className, tags.namespace], color: "var(--yellow)" },
  { tag: tags.variableName, color: "var(--fg)" },
  { tag: tags.operator, color: "var(--cyan)", fontWeight: "600" },
  { tag: tags.punctuation, color: "var(--fg-muted)" },
  { tag: [tags.heading], color: "var(--blue)", fontWeight: "700" },
  { tag: [tags.emphasis], fontStyle: "italic" },
  { tag: [tags.strong], fontWeight: "700" },
  { tag: [tags.link, tags.url], color: "var(--blue)", textDecoration: "underline" },
  { tag: [tags.monospace], color: "var(--cyan)" },
  { tag: [tags.quote], color: "var(--comment)" },
  { tag: [tags.invalid], color: "var(--red)" },
]);

const editorTheme = EditorView.theme(
  {
    "&": {
      height: "100%",
      width: "100%",
      backgroundColor: "var(--bg)",
      color: "var(--fg)",
      fontSize: "var(--code-fs)",
    },
    "&.cm-focused": {
      outline: "none",
    },
    ".cm-scroller": {
      fontFamily: "var(--font-mono)",
      fontSize: "var(--code-fs)",
      lineHeight: "var(--code-lh)",
      overflow: "auto",
      WebkitOverflowScrolling: "touch",
      overscrollBehavior: "contain",
      touchAction: "pan-x pan-y",
      scrollbarWidth: "none",
    },
    ".cm-scroller::-webkit-scrollbar": {
      width: "0",
      height: "0",
      display: "none",
    },
    ".cm-content": {
      caretColor: "var(--cyan)",
      padding: "var(--code-pad-top) 0 var(--code-pad-bottom) 0",
      minHeight: "100%",
      fontFamily: "var(--font-mono)",
      fontSize: "var(--code-fs)",
      lineHeight: "var(--code-lh)",
      fontVariantLigatures: "none",
      WebkitTextSizeAdjust: "100%",
      textSizeAdjust: "100%",
    },
    ".cm-line": {
      padding: "0 var(--code-pad-right) 0 var(--code-pad-left)",
      lineHeight: "var(--code-lh)",
      WebkitTextSizeAdjust: "100%",
      textSizeAdjust: "100%",
    },
    ".cm-gutters": {
      backgroundColor: "var(--bg-dark)",
      color: "var(--comment)",
      borderRight: "1px solid var(--border)",
      fontFamily: "var(--font-mono)",
      fontSize: "var(--code-fs)",
      lineHeight: "var(--code-lh)",
      minHeight: "100%",
      userSelect: "none",
      WebkitUserSelect: "none",
    },
    ".cm-lineNumbers .cm-gutterElement": {
      padding: "0 7px 0 8px",
      minWidth: "0",
      fontSize: "0.86em",
      lineHeight: "var(--code-lh)",
      opacity: "0.72",
      textAlign: "right",
      fontVariantNumeric: "tabular-nums",
      cursor: "pointer",
      WebkitTextSizeAdjust: "100%",
      textSizeAdjust: "100%",
    },
    ".cm-lineNumbers .cm-gutterElement.cm-activeLineGutter": {
      color: "var(--cyan)",
      fontWeight: "700",
      opacity: "1",
      backgroundColor: "rgba(82,122,200,0.24)",
      boxShadow: "inset -3px 0 0 var(--cyan)",
    },
    ".cm-lineNumbers .cm-gutterElement.cm-error-gutter": {
      color: "var(--red)",
      fontWeight: "700",
      opacity: "1",
      backgroundColor: "rgba(255,117,127,0.16)",
      boxShadow: "inset -2px 0 0 var(--red)",
    },
    ".cm-activeLine": {
      backgroundColor: "rgba(82,122,200,0.18)",
      boxShadow: "inset 3px 0 0 var(--blue)",
    },
    ".cm-error-line": {
      backgroundColor: "rgba(255,117,127,0.12)",
      boxShadow: "inset 2px 0 0 var(--red)",
    },
    ".cm-content ::selection": {
      backgroundColor: "rgba(82,140,220,0.48)",
      color: "inherit",
    },
    ".cm-content::selection": {
      backgroundColor: "rgba(82,140,220,0.48)",
    },
    ".cm-selectionBackground": {
      backgroundColor: "rgba(82,140,220,0.40)",
    },
  },
  { dark: true }
);

const setErrorLineEffect = StateEffect.define();

const errorLineField = StateField.define({
  create: () => -1,
  update(value, tr) {
    for (const effect of tr.effects) {
      if (effect.is(setErrorLineEffect)) return effect.value;
    }
    return tr.docChanged ? -1 : value;
  },
});

const errorGutterMarker = new (class extends GutterMarker {
  constructor() {
    super();
    this.elementClass = "cm-error-gutter";
  }
})();

const errorLineDecorations = EditorView.decorations.compute([errorLineField, "doc"], (state) => {
  const lineNo = state.field(errorLineField);
  if (!Number.isFinite(lineNo) || lineNo < 1 || lineNo > state.doc.lines) return Decoration.none;
  const line = state.doc.line(lineNo);
  return Decoration.set([Decoration.line({ class: "cm-error-line" }).range(line.from)]);
});

const errorGutterClasses = gutterLineClass.compute([errorLineField, "doc"], (state) => {
  const lineNo = state.field(errorLineField);
  if (!Number.isFinite(lineNo) || lineNo < 1 || lineNo > state.doc.lines) return RangeSet.empty;
  const line = state.doc.line(lineNo);
  return RangeSet.of([errorGutterMarker.range(line.from)]);
});

const PAIR_OPEN = { "(": ")", "{": "}", "[": "]", '"': '"', "'": "'" };
const PAIR_CLOSE = new Set([")", "}", "]", '"', "'"]);

function languageFor(langId) {
  if (langId === "lua") return luaLanguage;
  if (langId === "json") return json();
  if (langId === "md" || langId === "markdown") return markdown();
  return [];
}

class PluseCodeMirror {
  constructor(parent, options = {}) {
    this.parent = parent;
    this.options = options;
    this.wrapCompartment = new Compartment();
    this.wrapOn = Boolean(options.wordWrap);
    this.states = new Map();
    this.currentKey = null;
    this.currentLang = "lua";
    this.suppressUpdates = false;
    this.locked = false;

    this.view = new EditorView({
      state: this.makeState(options.initialDoc || "", options.initialLang || "lua"),
      parent,
    });

    this.view.scrollDOM.addEventListener(
      "scroll",
      () => {
        if (typeof this.options.onScroll === "function") this.options.onScroll();
      },
      { passive: true }
    );
  }

  makeState(text, langId) {
    return EditorState.create({
      doc: text,
      extensions: this.buildExtensions(langId),
    });
  }

  buildExtensions(langId) {
    const self = this;
    return [
      lineNumbers({
        domEventHandlers: {
          click(view, line) {
            if (typeof self.options.onGutterClick === "function") {
              const lineNo = view.state.doc.lineAt(line.from).number;
              self.options.onGutterClick(lineNo);
            }
            return true;
          },
        },
      }),
      highlightActiveLine(),
      highlightActiveLineGutter(),
      history(),
      indentUnit.of("  "),
      EditorState.tabSize.of(2),
      EditorView.contentAttributes.of({
        spellcheck: "false",
        autocorrect: "off",
        autocapitalize: "off",
        translate: "no",
      }),
      this.wrapCompartment.of(this.wrapOn ? EditorView.lineWrapping : []),
      syntaxHighlighting(tokyoHighlight),
      languageFor(langId),
      errorLineField,
      errorLineDecorations,
      errorGutterClasses,
      editorTheme,
      Prec.highest(
        keymap.of([
          { key: "Tab", run: (view) => this.cmdTab(view), shift: (view) => this.cmdIndentLess(view) },
          { key: "Enter", run: (view) => this.cmdEnter(view) },
          { key: "Backspace", run: (view) => this.cmdSmartBackspace(view) },
          { key: "Mod-/", run: () => this.toggleComment() },
          { key: "Mod-d", run: () => this.duplicateLine() },
          { key: "Alt-ArrowUp", run: () => this.moveLine(-1) },
          { key: "Alt-ArrowDown", run: () => this.moveLine(1) },
          {
            key: "Mod-g",
            run: () => {
              if (typeof this.options.onGoto === "function") {
                this.options.onGoto();
                return true;
              }
              return false;
            },
          },
        ])
      ),
      keymap.of([...historyKeymap, ...defaultKeymap]),
      EditorView.domEventHandlers({
        keydown: (event, view) => this.handleKeydown(event, view),
      }),
      EditorView.updateListener.of((update) => this.handleUpdate(update)),
    ];
  }

  handleUpdate(update) {
    if (this.suppressUpdates) return;
    if (typeof this.options.onUpdate === "function") {
      this.options.onUpdate({
        docChanged: update.docChanged,
        selectionSet: update.selectionSet,
        focusChanged: update.focusChanged,
        hasFocus: update.view.hasFocus,
        suppressAutocomplete: this.locked,
      });
    }
  }

  handleKeydown(event, view) {
    if (event.defaultPrevented) return false;
    if (event.isComposing || event.keyCode === 229) return false;
    if (event.ctrlKey || event.metaKey || event.altKey) return false;
    const key = event.key;
    const sel = view.state.selection.main;

    if (PAIR_OPEN[key]) {
      event.preventDefault();
      const { from, to } = sel;
      if (from !== to) {
        const selected = view.state.doc.sliceString(from, to);
        view.dispatch({
          changes: { from, to, insert: key + selected + PAIR_OPEN[key] },
          selection: { anchor: from + 1, head: from + 1 + selected.length },
          scrollIntoView: true,
          userEvent: "input",
        });
      } else {
        view.dispatch({
          changes: { from, to, insert: key + PAIR_OPEN[key] },
          selection: { anchor: from + 1, head: from + 1 },
          scrollIntoView: true,
          userEvent: "input",
        });
      }
      return true;
    }

    if (PAIR_CLOSE.has(key) && sel.empty) {
      const nextChar = view.state.doc.sliceString(sel.head, sel.head + 1);
      if (nextChar === key) {
        event.preventDefault();
        view.dispatch({ selection: { anchor: sel.head + 1, head: sel.head + 1 } });
        return true;
      }
    }
    return false;
  }

  cmdTab(view) {
    if (view.state.selection.ranges.some((r) => !r.empty)) return indentMore(view);
    view.dispatch({
      changes: { from: view.state.selection.main.from, to: view.state.selection.main.to, insert: "  " },
      selection: { anchor: view.state.selection.main.from + 2 },
      scrollIntoView: true,
      userEvent: "input",
    });
    return true;
  }

  cmdIndentLess(view) {
    return indentLess(view);
  }

  cmdSmartBackspace(view) {
    const sel = view.state.selection.main;
    if (!sel.empty || sel.from === 0) return false;
    const before = view.state.doc.sliceString(sel.from - 1, sel.from);
    const after = view.state.doc.sliceString(sel.from, sel.from + 1);
    if (PAIR_OPEN[before] && after === PAIR_OPEN[before]) {
      view.dispatch({
        changes: { from: sel.from - 1, to: sel.from + 1, insert: "" },
        selection: { anchor: sel.from - 1, head: sel.from - 1 },
        scrollIntoView: true,
        userEvent: "delete.backward",
      });
      return true;
    }
    return false;
  }

  cmdEnter(view) {
    const sel = view.state.selection.main;
    const line = view.state.doc.lineAt(sel.from);
    const before = view.state.doc.sliceString(line.from, sel.from);
    const indent = (before.match(/^(\s*)/) || ["", ""])[1];
    const extra =
      /\b(then|do|repeat|else)\s*$/.test(before) ||
      /\bfunction\b[^(]*\([^)]*\)\s*$/.test(before) ||
      /[\{\(\[]\s*$/.test(before)
        ? "  "
        : "";
    if (!indent && !extra) return false;
    const insert = "\n" + indent + extra;
    view.dispatch({
      changes: { from: sel.from, to: sel.to, insert },
      selection: { anchor: sel.from + insert.length, head: sel.from + insert.length },
      scrollIntoView: true,
      userEvent: "input",
    });
    return true;
  }

  // ---- documents ----

  openDocument(key, text, langId = "lua") {
    if (this.currentKey !== null) this.states.set(this.currentKey, this.view.state);
    let state = this.states.get(key);
    if (!state || state.doc.toString() !== text) {
      state = this.makeState(text, langId);
      this.states.set(key, state);
    }
    this.currentKey = key;
    this.currentLang = langId;
    this.suppressUpdates = true;
    try {
      this.view.setState(state);
      this.view.dispatch({
        selection: { anchor: 0, head: 0 },
        userEvent: "select",
      });
      this.view.scrollDOM.scrollTop = 0;
      this.view.scrollDOM.scrollLeft = 0;
      this.states.set(key, this.view.state);
    } finally {
      this.suppressUpdates = false;
    }
    this.view.requestMeasure();
  }

  renameDocumentKey(oldKey, newKey) {
    if (oldKey === newKey) return;
    if (this.currentKey === oldKey) this.currentKey = newKey;
    const savedState = this.states.get(oldKey);
    if (savedState) this.states.set(newKey, savedState);
    this.states.delete(oldKey);
  }

  clearDocuments() {
    this.states.clear();
    this.currentKey = null;
  }

  getDoc() {
    return this.view.state.doc.toString();
  }

  getTextRange(from, to) {
    const length = this.view.state.doc.length;
    return this.view.state.doc.sliceString(Math.max(0, from), Math.min(length, to));
  }

  getDocLength() {
    return this.view.state.doc.length;
  }

  // ---- selection / cursor ----

  getCursorInfo() {
    const state = this.view.state;
    const head = state.selection.main.head;
    const line = state.doc.lineAt(head);
    return {
      pos: head,
      line: line.number,
      col: head - line.from + 1,
      selectionStart: state.selection.main.from,
      selectionEnd: state.selection.main.to,
    };
  }

  getSelection() {
    const sel = this.view.state.selection.main;
    return { from: sel.from, to: sel.to, head: sel.head, anchor: sel.anchor, empty: sel.empty };
  }

  setSelection(from, to = from, options = {}) {
    const len = this.view.state.doc.length;
    const a = Math.max(0, Math.min(len, Math.floor(from) || 0));
    const b = Math.max(0, Math.min(len, Math.floor(to) || 0));
    const effects = [];
    if (options.scroll === "center") {
      effects.push(EditorView.scrollIntoView(a, { y: "center" }));
    } else if (options.scroll === "start") {
      effects.push(EditorView.scrollIntoView(a, { y: "start", yMargin: 54 }));
    } else if (options.scroll === "nearest" || options.scroll === true) {
      effects.push(EditorView.scrollIntoView(a, { y: "nearest", yMargin: 24 }));
    }
    this.view.dispatch({
      selection: { anchor: a, head: b },
      effects,
      userEvent: "select",
    });
    if (options.focus !== false) this.view.focus();
  }

  selectAll() {
    this.view.dispatch({ selection: { anchor: 0, head: this.view.state.doc.length }, userEvent: "select" });
    this.view.focus();
  }

  focus() {
    this.view.focus();
  }

  blur() {
    this.view.contentDOM.blur();
  }

  hasFocus() {
    return this.view.hasFocus;
  }

  getCursorCoords() {
    try {
      const head = this.view.state.selection.main.head;
      const rect = this.view.coordsAtPos(head);
      if (!rect) return null;
      return { left: rect.left, right: rect.right, top: rect.top, bottom: rect.bottom };
    } catch {
      return null;
    }
  }

  goToLine(lineNum) {
    const doc = this.view.state.doc;
    const n = Math.max(1, Math.min(doc.lines, Math.floor(lineNum) || 1));
    const line = doc.line(n);
    this.view.dispatch({
      selection: { anchor: line.from, head: line.from },
      effects: EditorView.scrollIntoView(line.from, { y: "start", yMargin: 54 }),
      userEvent: "select",
    });
    this.view.focus();
  }

  scrollRangeIntoView(from, to = from, mode = "nearest") {
    const target = from === to ? from : from + (to - from) / 2;
    this.view.dispatch({
      effects: EditorView.scrollIntoView(target, { y: from === to ? mode : "center", yMargin: 24 }),
    });
  }

  // ---- changes ----

  insertToken(tok) {
    const sel = this.view.state.selection.main;
    let cursor = sel.from + tok.length;
    if (tok === "()" || tok === "{}" || tok === "[]" || tok === '""') cursor = sel.from + 1;
    else if (tok === "if  then") cursor = sel.from + 3;
    this.locked = true;
    try {
      this.view.dispatch({
        changes: { from: sel.from, to: sel.to, insert: tok },
        selection: { anchor: cursor, head: cursor },
        scrollIntoView: true,
        userEvent: "input",
      });
      this.view.focus();
    } finally {
      this.locked = false;
    }
  }

  replaceRange(from, to, text, cursorPos, options = {}) {
    const len = this.view.state.doc.length;
    const a = Math.max(0, Math.min(len, Math.floor(from) || 0));
    const b = Math.max(a, Math.min(len, Math.floor(to) || 0));
    const insert = String(text == null ? "" : text);
    const maxPos = len - (b - a) + insert.length;
    const rawPos = cursorPos == null ? a + insert.length : Math.floor(cursorPos);
    const pos = Math.max(0, Math.min(maxPos, Number.isFinite(rawPos) ? rawPos : a + insert.length));
    this.locked = true;
    try {
      this.view.dispatch({
        changes: { from: a, to: b, insert },
        selection: { anchor: pos, head: pos },
        scrollIntoView: options.scrollIntoView !== false,
        userEvent: "input",
      });
      if (options.focus !== false) this.view.focus();
    } finally {
      this.locked = false;
    }
  }

  replaceRanges(ranges, text, options = {}) {
    if (!ranges || !ranges.length) return;
    const len = this.view.state.doc.length;
    const insert = String(text == null ? "" : text);
    const norm = [];
    for (const r of ranges) {
      const from = Math.max(0, Math.min(len, Math.floor(r.from) || 0));
      const to = Math.max(from, Math.min(len, Math.floor(r.to) || 0));
      if (to > from) norm.push({ from, to });
    }
    // Sort and drop overlaps so CodeMirror never rejects the transaction.
    norm.sort((x, y) => x.from - y.from || x.to - y.to);
    const changes = [];
    let lastTo = -1;
    for (const r of norm) {
      if (r.from < lastTo) continue;
      changes.push({ from: r.from, to: r.to, insert });
      lastTo = r.to;
    }
    if (!changes.length) return;
    // Place the caret right after the first replacement (same as before).
    const caret = changes[0].from + insert.length;
    this.locked = true;
    try {
      this.view.dispatch({
        changes,
        selection: { anchor: caret, head: caret },
        scrollIntoView: true,
        userEvent: "input",
      });
      if (options.focus !== false) this.view.focus();
    } finally {
      this.locked = false;
    }
  }

  // ---- editor commands ----

  setErrorLine(lineNo) {
    const value = Number.isFinite(lineNo) && lineNo > 0 ? Math.floor(lineNo) : -1;
    this.view.dispatch({ effects: setErrorLineEffect.of(value) });
  }

  setWordWrap(on) {
    this.wrapOn = Boolean(on);
    const ext = this.wrapOn ? EditorView.lineWrapping : [];
    const kept = new Map();
    for (const [key, state] of this.states) {
      if (key === this.currentKey) continue;
      kept.set(key, state.update({ effects: this.wrapCompartment.reconfigure(ext) }).state);
    }
    this.states = kept;
    if (this.currentKey !== null) {
      this.view.dispatch({ effects: this.wrapCompartment.reconfigure(ext) });
      this.states.set(this.currentKey, this.view.state);
    }
    this.view.requestMeasure();
  }

  requestMeasure() {
    try {
      this.view.requestMeasure();
    } catch {
      // View may be detached during teardown.
    }
  }

  undo() {
    const ok = undo(this.view);
    if (ok) this.view.focus();
    return ok;
  }

  redo() {
    const ok = redo(this.view);
    if (ok) this.view.focus();
    return ok;
  }

  canUndo() {
    return undoDepth(this.view.state) > 0;
  }

  canRedo() {
    return redoDepth(this.view.state) > 0;
  }

  indentSelection(outdent = false) {
    const ok = outdent ? indentLess(this.view) : indentMore(this.view);
    if (ok) this.view.focus();
    return ok;
  }

  toggleComment() {
    const state = this.view.state;
    const sel = state.selection.main;
    let firstLineNo = state.doc.lineAt(sel.from).number;
    let lastLineNo = state.doc.lineAt(sel.to).number;
    if (!sel.empty && sel.to > 0 && state.doc.lineAt(sel.to).from === sel.to) lastLineNo -= 1;
    if (lastLineNo < firstLineNo) lastLineNo = firstLineNo;

    const lines = [];
    for (let n = firstLineNo; n <= lastLineNo; n++) lines.push(state.doc.line(n));
    const nonEmpty = lines.filter((l) => l.text.trim() !== "");
    if (!nonEmpty.length) return false;

    const isLua = this.currentLang === "lua";
    const prefix = isLua ? "-- " : "// ";
    const stripRe = isLua ? /^(\s*)--\s?/ : /^(\s*)\/\/\s?/;
    const allCommented = nonEmpty.every((l) => stripRe.test(l.text));
    const changes = [];
    for (const line of lines) {
      if (line.text.trim() === "") continue;
      if (allCommented) {
        const m = line.text.match(stripRe);
        if (!m) continue;
        changes.push({
          from: line.from + m[1].length,
          to: line.from + m[0].length,
          insert: "",
        });
      } else {
        const m = line.text.match(/^(\s*)/);
        const pos = line.from + (m ? m[1].length : 0);
        changes.push({ from: pos, to: pos, insert: prefix });
      }
    }
    if (!changes.length) return false;
    this.locked = true;
    try {
      this.view.dispatch({ changes, scrollIntoView: true, userEvent: "input" });
      this.view.focus();
    } finally {
      this.locked = false;
    }
    return true;
  }

  duplicateLine() {
    this.locked = true;
    try {
      const ok = copyLineDown(this.view);
      if (ok) this.view.focus();
      return ok;
    } finally {
      this.locked = false;
    }
  }

  deleteLine() {
    this.locked = true;
    try {
      const ok = cmDeleteLine(this.view);
      if (ok) this.view.focus();
      return ok;
    } finally {
      this.locked = false;
    }
  }

  moveLine(dir) {
    this.locked = true;
    try {
      const ok = dir < 0 ? moveLineUp(this.view) : moveLineDown(this.view);
      if (ok) this.view.focus();
      return ok;
    } finally {
      this.locked = false;
    }
  }

  destroy() {
    this.view.destroy();
  }
}

export function create(parent, options) {
  return new PluseCodeMirror(parent, options);
}
