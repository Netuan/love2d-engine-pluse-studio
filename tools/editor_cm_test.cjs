#!/usr/bin/env node
/**
 * Pluse Studio editor regression suite (CodeMirror 6 rebuild).
 *
 * Runs the bundled editor (editor/pluse-studio-preview.html and the Flutter
 * asset app/assets/editor/index.html) inside jsdom and asserts that cursor,
 * status bar, active-line highlight and gutter stay locked to the same line.
 *
 * Setup (once):
 *   cd editor && npm install --no-audit --no-fund
 * Run:
 *   node tools/editor_cm_test.cjs
 * Or with a preinstalled jsdom elsewhere:
 *   NODE_PATH=/path/to/node_modules node tools/editor_cm_test.cjs
 */
const fs = require('fs');
const path = require('path');
const assert = require('assert');

const root = path.resolve(__dirname, '..');
let jsdom;
try {
  jsdom = require('jsdom');
} catch (firstErr) {
  const bundled = path.join(root, 'editor', 'node_modules', 'jsdom');
  try {
    jsdom = require(bundled);
  } catch {
    console.error('Không tìm thấy jsdom. Chạy: cd editor && npm install --no-audit --no-fund');
    throw firstErr;
  }
}
const { JSDOM, VirtualConsole } = jsdom;
const previewPath = path.join(root, 'editor/pluse-studio-preview.html');
const assetPath = path.join(root, 'app/assets/editor/index.html');
const sourcePath = path.join(root, 'editor/index.html');
const vendorPath = path.join(root, 'editor/vendor/pluse-codemirror.js');


// Extract default file presets straight from editor/index.html so tests stay in sync.
const sourceHtml = fs.readFileSync(path.join(root, 'editor/index.html'), 'utf8');
function extractDefault(path) {
  const m = sourceHtml.match(new RegExp('"' + path.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '": \\{[\\s\\S]*?code: `([\\s\\S]*?)`'));
  if (!m) throw new Error('Cannot extract default ' + path);
  return m[1];
}
const DEFAULTS = { main: extractDefault('main.lua') };

let passed = 0;
const failures = [];
async function test(name, fn) {
  try { await fn(); passed++; console.log('PASS', name); }
  catch (e) { failures.push({ name, e }); console.log('FAIL', name, '-', e.message); }
}

function stubCanvas(window) {
  const grad = { addColorStop() {} };
  const ctx = new Proxy({
    setTransform() {}, createRadialGradient: () => grad, createLinearGradient: () => grad,
    fillRect() {}, clearRect() {}, beginPath() {}, closePath() {}, arc() {}, fill() {}, stroke() {},
    moveTo() {}, lineTo() {}, fillText() {}, save() {}, restore() {}, translate() {}, scale() {},
    measureText: (s) => ({ width: String(s).length * 7 }),
  }, { get(t, p) { if (p in t) return t[p]; return typeof p === 'string' ? () => {} : undefined; }, set(t, p, v) { t[p] = v; return true; } });
  window.HTMLCanvasElement.prototype.getContext = () => ctx;
}

function loadPage(html, { embed = false } = {}) {
  const errors = [];
  const messages = [];
  const vc = new VirtualConsole();
  vc.on('jsdomError', (e) => { if (!/Not implemented: HTMLCanvasElement/.test(e.message)) errors.push('jsdomError: ' + e.message); });
  vc.on('error', (m) => { errors.push('console.error: ' + m); });
  const dom = new JSDOM(html, {
    runScripts: 'dangerously',
    pretendToBeVisual: true,
    url: 'https://pluse.local/editor/index.html',
    virtualConsole: vc,
    beforeParse(window) {
      window.ResizeObserver = class { observe() {} disconnect() {} unobserve() {} };
      const rect = { left: 0, right: 0, top: 0, bottom: 0, width: 0, height: 0, x: 0, y: 0 };
      const rectList = { length: 0, item() { return null; }, [Symbol.iterator]: function* () {} };
      window.Range.prototype.getClientRects = function () { return rectList; };
      window.Range.prototype.getBoundingClientRect = function () { return rect; };
      window.Element.prototype.getClientRects = function () { return rectList; };
      stubCanvas(window);
      window.HTMLElement.prototype.setPointerCapture = function () {};
      window.HTMLElement.prototype.releasePointerCapture = function () {};
      if (embed) {
        window.PluseHost = { postMessage(m) { messages.push(JSON.parse(m)); } };
      }
    },
  });
  return { dom, window: dom.window, document: dom.window.document, errors, messages };
}

function keydown(window, target, init) {
  const ev = new window.KeyboardEvent('keydown', { bubbles: true, cancelable: true, ...init });
  target.dispatchEvent(ev);
  return ev;
}

function pointer(window, target, type, x = 10, y = 10) {
  const ev = new window.MouseEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y });
  Object.defineProperty(ev, 'pointerId', { value: 1 });
  target.dispatchEvent(ev);
}

function lineAndColFromStatus(document) {
  const m = (document.getElementById('cursor-pos').textContent || '').match(/^Ln (\d+), Col (\d+)$/);
  assert(m, 'status must be Ln x, Col y; got ' + document.getElementById('cursor-pos').textContent);
  return { line: Number(m[1]), col: Number(m[2]) };
}

function assertCursorAligned(window, document, expectedLine, expectedCol) {
  const cm = window.__pluseCm;
  const info = cm.getCursorInfo();
  assert.strictEqual(info.line, expectedLine, 'engine line ' + info.line + ' !== ' + expectedLine);
  if (expectedCol !== undefined) assert.strictEqual(info.col, expectedCol, 'engine col ' + info.col + ' !== ' + expectedCol);
  const status = lineAndColFromStatus(document);
  assert.deepStrictEqual(status, { line: expectedLine, col: expectedCol }, 'status matches expected');
  assert.strictEqual(status.line, info.line, 'status line matches engine');
  assert.strictEqual(status.col, info.col, 'status col matches engine');

  const lines = Array.from(document.querySelectorAll('.cm-line'));
  const activeLines = Array.from(document.querySelectorAll('.cm-activeLine'));
  assert.strictEqual(activeLines.length, 1, 'exactly one active line');
  const activeIdx = lines.indexOf(activeLines[0]);
  assert(activeIdx >= 0, 'active line is one of rendered .cm-line rows');
  const doc = cm.view.state.doc;
  const expectedText = doc.line(expectedLine).text;
  assert.strictEqual(activeLines[0].textContent, expectedText, 'active line DOM text equals document line text');

  const gutters = Array.from(document.querySelectorAll('.cm-lineNumbers .cm-gutterElement'))
    .filter((el) => !/visibility:\s*hidden/.test(el.getAttribute('style') || ''));
  const activeGutters = Array.from(document.querySelectorAll('.cm-lineNumbers .cm-gutterElement.cm-activeLineGutter'));
  assert.strictEqual(activeGutters.length, 1, 'exactly one active gutter row');
  assert.strictEqual(activeGutters[0].textContent.trim(), String(expectedLine), 'active gutter label equals line');
  const gIdx = gutters.indexOf(activeGutters[0]);
  assert(gIdx >= 0, 'active gutter row is a rendered row');
  // The active line row and active gutter row must be at the same rendered index.
  assert.strictEqual(gIdx, activeIdx, 'active gutter row index equals active line row index');
  // For fully rendered small docs the row index maps 1:1 to the line number.
  if (lines.length === doc.lines) {
    assert.strictEqual(activeIdx + 1, expectedLine, 'active line DOM row ' + (activeIdx + 1) + ' must equal ' + expectedLine);
    for (let i = 0; i < gutters.length; i++) {
      assert.strictEqual(gutters[i].textContent.trim(), String(i + 1), 'gutter row ' + (i + 1) + ' label aligned');
    }
  }
}

(async () => {
  // Static bundle checks
  await test('bundle_editor inlines CM6 + bridge and leaves no external script', () => {
    for (const file of [previewPath, assetPath]) {
      const html = fs.readFileSync(file, 'utf8');
      assert(!/<script[^>]+src=/.test(html), file + ' has external script');
      assert(/PluseCM/.test(html), file + ' contains PluseCM bundle');
      assert(/Palette|tokyoHighlight|cm-scroller|cm-activeLine/.test(html), file + ' contains CM theme');
      assert(/window\.__pluseCm = cm/.test(html), file + ' wires CM controller');
      assert(!/id="code-input"/.test(html), file + ' still has legacy textarea');
      assert(!/id="gutter"/.test(html), file + ' still has legacy gutter');
      assert(!/id="code-highlight"/.test(html), file + ' still has legacy highlight layer');
      assert(!/id="hscroll"/.test(html), file + ' still has legacy hscroll');
      assert(!/function startCursorWatcher|function scheduleCursorRefresh/.test(html), file + ' still has legacy cursor watcher');
    }
    const src = fs.readFileSync(sourcePath, 'utf8');
    assert(/<script src="vendor\/pluse-codemirror\.js"><\/script>/.test(src), 'source includes vendor CM script');
    const vendor = fs.readFileSync(vendorPath, 'utf8');
    assert(/var PluseCM=/.test(vendor), 'vendor bundle exposes global PluseCM');
    assert(vendor.length > 100000, 'vendor bundle is non-trivial');
  });

  // Embedded page (Flutter WebView)
  const embed = loadPage(fs.readFileSync(assetPath, 'utf8'), { embed: true });
  await new Promise((r) => setTimeout(r, 60));
  const ew = embed.window, ed = embed.document;

  await test('embedded page boots CodeMirror with no runtime errors', () => {
    assert.deepStrictEqual(embed.errors, []);
    assert(ed.getElementById('app-shell').classList.contains('embedded'));
    assert(ew.PluseCM && typeof ew.PluseCM.create === 'function');
    assert(ew.__pluseCm);
    assert.strictEqual(ew.__plusePerf.engine, 'codemirror6');
    assert.strictEqual(ed.querySelectorAll('.cm-editor').length, 1);
    const content = ed.querySelector('.cm-content');
    assert(content, '.cm-content exists');
    assert.strictEqual(content.getAttribute('contenteditable'), 'true');
    assert.strictEqual(content.getAttribute('spellcheck'), 'false');
    assert.strictEqual(content.getAttribute('autocorrect'), 'off');
    assert.strictEqual(content.getAttribute('autocapitalize'), 'off');
    assert(ed.querySelector('.cm-gutters .cm-lineNumbers'), 'line-number gutter rendered');
    assert(ed.querySelector('.cm-gutters').getAttribute('aria-hidden') === 'true', 'gutter aria-hidden');
  });

  await test('embedded chrome hidden while editor surface visible', () => {
    assert.strictEqual(ew.getComputedStyle(ed.querySelector('.topbar')).display, 'none');
    assert.strictEqual(ew.getComputedStyle(ed.querySelector('.bottom-nav')).display, 'none');
    assert.strictEqual(ew.getComputedStyle(ed.getElementById('view-code')).display, 'flex');
    assert.notStrictEqual(ew.getComputedStyle(ed.querySelector('.quick-bar')).display, 'none');
  });

  await test('initial cursor/status/active-line/gutter are aligned on line 1', () => {
    assertCursorAligned(ew, ed, 1, 1);
    const cm = ew.__pluseCm;
    assert(ed.querySelectorAll('.cm-line').length > 0, 'doc lines rendered');
    assert.strictEqual(ed.querySelector('.cm-line').textContent, cm.view.state.doc.line(1).text, 'first rendered line matches doc line 1');
    assert(cm.getDoc().includes('local pluse_math = require("src.pluse_math")'));
  });

  await test('theme/syntax CSS uses Tokyo Night vars and CM tokens', () => {
    const css = Array.from(ed.querySelectorAll('style')).map((s) => s.textContent).join('\n');
    for (const token of ['var(--purple)', 'var(--green)', 'var(--orange)', 'var(--comment)', 'var(--cyan)', 'var(--code-fs)', 'var(--code-lh)', 'var(--code-pad-top)', 'var(--code-pad-left)', '.cm-activeLine', '.cm-activeLineGutter', '.cm-error-line', '.cm-error-gutter', '.cm-scroller']) {
      assert(css.includes(token), 'CSS includes ' + token);
    }
    const spans = Array.from(ed.querySelectorAll('.cm-line span')).filter((s) => /^ͼ/.test(s.className));
    assert(spans.length > 5, 'syntax tokens rendered as highlighted spans');
    const cm = ew.__pluseCm;
    assert(cm.view.state.doc.lines > 20);
  });

  await test('cursor movement invariant across every line of a full-document test', () => {
    const cm = ew.__pluseCm;
    const small = Array.from({ length: 12 }, (_, i) => `local v${i + 1} = ${i + 1}`).join('\n');
    cm.replaceRange(0, cm.getDoc().length, small, 0, { focus: false });
    const doc = cm.view.state.doc;
    assert.strictEqual(ed.querySelectorAll('.cm-line').length, 12, 'all 12 lines rendered');
    for (let ln = 1; ln <= doc.lines; ln++) {
      const line = doc.line(ln);
      const col = Math.min(4, line.length) + 1; // 1-based column
      cm.setSelection(line.from + (col - 1), line.from + (col - 1), { focus: false });
      assertCursorAligned(ew, ed, ln, col);
    }
    for (let ln = 12; ln >= 1; ln--) {
      const line = doc.line(ln);
      cm.setSelection(line.to, line.to, { focus: false });
      assertCursorAligned(ew, ed, ln, line.length + 1);
    }
    // Restore main.lua and verify far jump via goToLine (scrolls viewport + renders active markup)
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
    cm.goToLine(48);
    assertCursorAligned(ew, ed, 48, 1);
    assert.strictEqual(ed.querySelector('.cm-activeLineGutter').textContent.trim(), '48');
    cm.goToLine(1);
    assert.strictEqual(cm.getCursorInfo().line, 1);
    // cursor status line still reflects engine after viewport scroll
    assert.strictEqual(ed.getElementById('cursor-pos').textContent, 'Ln 1, Col 1');
  });

  await test('selection range updates status and remains aligned', () => {
    const cm = ew.__pluseCm;
    const doc = cm.view.state.doc;
    const a = doc.line(4).from + 1;
    const b = doc.line(6).from + 3;
    cm.setSelection(a, b, { focus: false });
    const info = cm.getCursorInfo();
    assert.strictEqual(info.line, 6);
    assert.strictEqual(info.col, 4);
    assertCursorAligned(ew, ed, 6, 4);
    const sel = cm.getSelection();
    assert.strictEqual(sel.from, Math.min(a, b));
    assert.strictEqual(sel.to, Math.max(a, b));
    assert.strictEqual(sel.empty, false);
  });

  await test('editing updates buffer, dirty indicator, undo/redo and leaves line sync exact', () => {
    const cm = ew.__pluseCm;
    const doc0 = cm.getDoc();
    const line3 = cm.view.state.doc.line(3);
    cm.setSelection(line3.to, line3.to, { focus: false });
    cm.insertToken(' -- edited');
    assert(cm.getDoc().includes('-- edited'));
    assert.notStrictEqual(cm.getDoc(), doc0);
    assertCursorAligned(ew, ed, 3, line3.length + 1 + ' -- edited'.length);
    assert.strictEqual(ed.getElementById('btn-undo').disabled, false, 'undo enabled after edit');
    assert(ed.getElementById('save-state-label').textContent.includes('unsaved'), 'dirty indicator set');
    assert(ed.querySelector('.file-tab.active .dirty-dot'), 'active tab shows dirty dot');
    // undo
    ed.getElementById('btn-undo').click();
    assert.strictEqual(cm.getDoc(), doc0, 'undo restores document');
    assert.strictEqual(ed.getElementById('btn-redo').disabled, false, 'redo enabled after undo');
    assertCursorAligned(ew, ed, 3, line3.length + 1);
    ed.getElementById('btn-redo').click();
    assert(cm.getDoc().includes('-- edited'), 'redo reapplies edit');
    assertCursorAligned(ew, ed, 3, line3.length + 1 + ' -- edited'.length);
    // restore original for subsequent tests via undo? replace whole doc with exact original to keep stable
    cm.replaceRange(0, cm.getDoc().length, doc0, 0, { focus: false });
    assert.strictEqual(cm.getDoc(), doc0);
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('quick token insert places cursor correctly and aligns DOM', () => {
    const cm = ew.__pluseCm;
    const chip = ed.querySelector('.qchip[data-tok="if  then"]');
    pointer(ew, chip, 'pointerdown');
    pointer(ew, chip, 'pointerup');
    const doc = cm.getDoc();
    assert(doc.startsWith('if  then'), 'quick chip inserted at cursor');
    assertCursorAligned(ew, ed, 1, 4); // cursor after "if "
    // pair chip
    const pair = ed.querySelector('.qchip[data-tok="()"]');
    pointer(ew, pair, 'pointerdown');
    pointer(ew, pair, 'pointerup');
    assert(cm.getDoc().startsWith('if () then'), 'pair chip inserted');
    assertCursorAligned(ew, ed, 1, 5); // cursor inside ()
    // restore doc
    const cm2 = ew.__pluseCm;
    cm2.setSelection(0, 0, { focus: false });
    // select all then replace via API
    cm2.replaceRange(0, cm2.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assert.strictEqual(cm2.getDoc(), DEFAULTS.main);
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('keyboard Enter smart-indent, Tab/Shift-Tab, pairs, smart backspace work', () => {
    const cm = ew.__pluseCm;
    const content = ed.querySelector('.cm-content');
    cm.replaceRange(0, cm.getDoc().length, 'if x then', 9, { focus: false });
    assertCursorAligned(ew, ed, 1, 10);
    let ev = keydown(ew, content, { key: 'Enter', code: 'Enter' });
    assert(ev.defaultPrevented, 'smart Enter prevented default');
    assert.strictEqual(cm.getDoc(), 'if x then\n  ');
    assertCursorAligned(ew, ed, 2, 3);
    // Tab inserts two spaces
    ev = keydown(ew, content, { key: 'Tab', code: 'Tab' });
    assert(ev.defaultPrevented, 'Tab prevented default');
    assert.strictEqual(cm.getDoc(), 'if x then\n    ');
    assertCursorAligned(ew, ed, 2, 5);
    // Shift-Tab removes two spaces
    ev = keydown(ew, content, { key: 'Tab', code: 'Tab', shiftKey: true });
    assert.strictEqual(cm.getDoc(), 'if x then\n  ');
    assertCursorAligned(ew, ed, 2, 3);
    // pair auto-close via keydown "("
    ev = keydown(ew, content, { key: '(', code: 'Digit9', shiftKey: true });
    assert(ev.defaultPrevented, 'pair key prevented default');
    assert.strictEqual(cm.getDoc(), 'if x then\n  ()');
    assertCursorAligned(ew, ed, 2, 4);
    // overtype ")" moves past existing close
    ev = keydown(ew, content, { key: ')', code: 'Digit0', shiftKey: true });
    assert(ev.defaultPrevented, 'overtype prevented default');
    assert.strictEqual(cm.getDoc(), 'if x then\n  ()');
    assertCursorAligned(ew, ed, 2, 5);
    // smart backspace deletes empty pair
    const line2 = cm.view.state.doc.line(2);
    cm.setSelection(line2.from + 3, line2.from + 3, { focus: false });
    assertCursorAligned(ew, ed, 2, 4);
    ev = keydown(ew, content, { key: 'Backspace', code: 'Backspace' });
    assert(ev.defaultPrevented, 'smart backspace prevented default');
    assert.strictEqual(cm.getDoc(), 'if x then\n  ');
    assertCursorAligned(ew, ed, 2, 3);
    // named function declaration also gets smart indent
    const fnDecl = 'local function foo()';
    cm.replaceRange(0, cm.getDoc().length, fnDecl, fnDecl.length, { focus: false });
    ev = keydown(ew, content, { key: 'Enter', code: 'Enter' });
    assert(ev.defaultPrevented, 'Enter after function declaration prevented default');
    assert.strictEqual(cm.getDoc(), 'local function foo()\n  ');
    assertCursorAligned(ew, ed, 2, 3);
    // restore
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('line commands (comment/duplicate/delete/move/indent) keep status aligned', () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, 'local a = 1\nlocal b = 2\nlocal c = 3', 0, { focus: false });
    cm.setSelection(2, 2, { focus: false }); // line 1 col 3
    cm.toggleComment();
    assert.strictEqual(cm.getDoc().split('\n')[0], '-- local a = 1');
    cm.toggleComment();
    assert.strictEqual(cm.getDoc().split('\n')[0], 'local a = 1');
    cm.duplicateLine();
    assert.strictEqual(cm.getDoc().split('\n').length, 4);
    assert.strictEqual(cm.getDoc().split('\n')[1], 'local a = 1');
    assert.strictEqual(cm.getCursorInfo().line, 2);
    assertCursorAligned(ew, ed, 2, 3);
    // move line 2 down -> line 3
    cm.moveLine(1);
    assert.strictEqual(cm.getDoc().split('\n')[2], 'local a = 1');
    assertCursorAligned(ew, ed, 3, 3);
    // move back up
    cm.moveLine(-1);
    assertCursorAligned(ew, ed, 2, 3);
    // delete duplicated line
    cm.deleteLine();
    assert.strictEqual(cm.getDoc(), 'local a = 1\nlocal b = 2\nlocal c = 3');
    // indent/outdent selection on lines 2..3
    const doc = cm.view.state.doc;
    cm.setSelection(doc.line(2).from, doc.line(3).to, { focus: false });
    cm.indentSelection(false);
    assert.strictEqual(cm.getDoc(), 'local a = 1\n  local b = 2\n  local c = 3');
    cm.indentSelection(true);
    assert.strictEqual(cm.getDoc(), 'local a = 1\nlocal b = 2\nlocal c = 3');
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('Lua check shows error line in text + gutter and edits clear it', () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, 'local ok = 1\nif true then\nprint(ok)', 0, { focus: false });
    ed.getElementById('btn-check-lua').click();
    const status = ed.getElementById('editor-status-msg');
    assert(status.className.includes('err'), 'status marked error');
    assert(status.textContent.includes("unclosed 'if'"), 'status describes unclosed if');
    const errLines = Array.from(ed.querySelectorAll('.cm-line.cm-error-line'));
    const allLines = Array.from(ed.querySelectorAll('.cm-line'));
    assert.strictEqual(errLines.length, 1, 'one error line decoration');
    assert.strictEqual(allLines.indexOf(errLines[0]) + 1, 2, 'error line decoration on line 2');
    const errGutters = Array.from(ed.querySelectorAll('.cm-lineNumbers .cm-gutterElement.cm-error-gutter'));
    assert.strictEqual(errGutters.length, 1, 'one error gutter marker');
    assert.strictEqual(errGutters[0].textContent.trim(), '2', 'error gutter label line 2');
    // check button jumps to error line
    assertCursorAligned(ew, ed, 2, 1);
    // typing clears error line and resets status
    cm.replaceRange(0, 0, '-- fix\n', 6, { focus: false });
    assert.strictEqual(ed.querySelectorAll('.cm-error-line').length, 0, 'error line cleared on edit');
    assert.strictEqual(ed.querySelectorAll('.cm-error-gutter').length, 0, 'error gutter cleared on edit');
    assert(status.className.includes('err') === false, 'status reset to default after edit');
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('autocomplete opens on typing, navigates and accepts while keeping alignment', () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, 'math', 4, { focus: false });
    // Real typing transaction (unlocked) triggers updateAutocomplete.
    cm.view.dispatch({ changes: { from: 4, insert: '.' }, selection: { anchor: 5 }, userEvent: 'input', scrollIntoView: true });
    const popup = ed.getElementById('ac-popup');
    assert(popup.classList.contains('open'), 'autocomplete opened');
    assert(popup.querySelectorAll('.ac-item').length > 0, 'autocomplete has items');
    const firstLabel = popup.querySelector('.ac-item span').textContent;
    keydown(ew, ed.querySelector('.cm-content'), { key: 'ArrowDown', code: 'ArrowDown' });
    const selected = popup.querySelector('.ac-item.selected span').textContent;
    assert.notStrictEqual(selected, firstLabel, 'ArrowDown moved selection');
    keydown(ew, ed.querySelector('.cm-content'), { key: 'ArrowUp', code: 'ArrowUp' });
    assert.strictEqual(popup.querySelector('.ac-item.selected span').textContent, firstLabel, 'ArrowUp moved back');
    keydown(ew, ed.querySelector('.cm-content'), { key: 'Tab', code: 'Tab' });
    assert(!popup.classList.contains('open'), 'popup closes after accept');
    assert(cm.getDoc().startsWith(firstLabel + '('), 'accepted suggestion inserted; got ' + cm.getDoc());
    assert(firstLabel.startsWith('math.'), 'suggestion is a math API: ' + firstLabel);
    const info = cm.getCursorInfo();
    assert.strictEqual(cm.getDoc().endsWith(')'), true, 'function call closed');
    assert.strictEqual(info.col, cm.getDoc().length, 'cursor placed before final )');
    assertCursorAligned(ew, ed, 1, info.col);
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('find / goto / replace-all work through CM API', () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, 'foo foo\nbar foo\nfoo', 0, { focus: false });
    ed.getElementById('btn-find-toggle').click();
    const findInput = ed.getElementById('find-input');
    findInput.value = 'foo';
    findInput.dispatchEvent(new ew.Event('input', { bubbles: true }));
    assert.strictEqual(ed.getElementById('find-count').textContent, '1/4', 'find count all matches');
    ed.getElementById('btn-find-next').click();
    assert.strictEqual(ed.getElementById('find-count').textContent, '2/4');
    const sel = cm.getSelection();
    assert.strictEqual(cm.getDoc().slice(sel.from, sel.to), 'foo');
    assertCursorAligned(ew, ed, cm.getCursorInfo().line, cm.getCursorInfo().col);
    const repInput = ed.getElementById('replace-input');
    repInput.value = 'baz';
    ed.getElementById('btn-replace-all').click();
    assert.strictEqual(cm.getDoc(), 'baz baz\nbar baz\nbaz');
    assert.strictEqual(ed.getElementById('find-count').textContent, '0/0', 'no matches after replace');
    // goto line
    cm.setSelection(0, 0, { focus: false });
    ed.getElementById('goto-input').value = '3';
    ed.getElementById('btn-goto-ok').click();
    const line3 = cm.view.state.doc.line(3);
    assertCursorAligned(ew, ed, 3, 1);
    assert.strictEqual(cm.getSelection().head, line3.from);
    // one replace
    findInput.value = 'baz';
    findInput.dispatchEvent(new ew.Event('input', { bubbles: true }));
    assert.strictEqual(ed.getElementById('find-count').textContent, '1/4');
    repInput.value = 'qux';
    ed.getElementById('btn-replace-one').click();
    assert.strictEqual(cm.getDoc(), 'qux baz\nbar baz\nbaz');
    ed.getElementById('btn-find-close').click();
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('word wrap toggle reconfigures CM and preserves cursor/doc', () => {
    const cm = ew.__pluseCm;
    const doc = cm.getDoc();
    const content = ed.querySelector('.cm-content');
    const before = content.classList.contains('cm-lineWrapping');
    cm.setSelection(12, 12, { focus: false });
    ed.getElementById('btn-wrap-toggle').click();
    assert.notStrictEqual(content.classList.contains('cm-lineWrapping'), before, 'wrapping class toggled');
    assert.strictEqual(ed.getElementById('btn-wrap-toggle').classList.contains('active'), !before);
    assert.strictEqual(cm.getDoc(), doc, 'doc preserved across wrap toggle');
    assertCursorAligned(ew, ed, 1, 13);
    ed.getElementById('btn-wrap-toggle').click();
    assert.strictEqual(content.classList.contains('cm-lineWrapping'), before, 'wrapping restored');
    assertCursorAligned(ew, ed, 1, 13);
  });

  await test('font size A-/A+ clamps and updates CSS variable without losing cursor sync', () => {
    const cm = ew.__pluseCm;
    for (let i = 0; i < 20; i++) ed.getElementById('btn-font-dec').click();
    assert.strictEqual(ed.documentElement.style.getPropertyValue('--code-fs'), '9.5px');
    assert.strictEqual(ed.documentElement.style.getPropertyValue('--code-lh'), '15px');
    assertCursorAligned(ew, ed, 1, 13);
    for (let i = 0; i < 30; i++) ed.getElementById('btn-font-inc').click();
    assert.strictEqual(ed.documentElement.style.getPropertyValue('--code-fs'), '16px');
    assert.strictEqual(ed.documentElement.style.getPropertyValue('--code-lh'), '25px');
    assertCursorAligned(ew, ed, 1, 13);
    for (let i = 0; i < 9; i++) ed.getElementById('btn-font-dec').click();
    assert.strictEqual(ed.documentElement.style.getPropertyValue('--code-fs'), '11.5px');
  });

  await test('file switching via host bridge updates doc/status/gutter and notifies host', () => {
    const cm = ew.__pluseCm;
    const beforeMsgs = embed.messages.length;
    const ok = ew.__pluseOpenFile('src/pluse_math.lua');
    assert.strictEqual(ok, true);
    assert(cm.getDoc().includes('pluse_math.clamp'));
    assert.strictEqual(ed.querySelector('.file-tab.active').textContent.includes('pluse_math.lua'), true);
    assertCursorAligned(ew, ed, 1, 1);
    const newMsgs = embed.messages.slice(beforeMsgs).filter((m) => m.type === 'file');
    assert(newMsgs.length >= 1 && newMsgs[newMsgs.length - 1].payload.path === 'src/pluse_math.lua', 'host notified of active file');
    // reopen main.lua
    assert.strictEqual(ew.__pluseOpenFile('main.lua'), true);
    assert.strictEqual(cm.getDoc(), DEFAULTS.main);
    assertCursorAligned(ew, ed, 1, 1);
    // unknown file
    assert.strictEqual(ew.__pluseOpenFile('nope.lua'), false);
    // clicking another file tab switches document and resets cursor to 1:1
    const mathTab = Array.from(ed.querySelectorAll('.file-tab')).find((t) => t.textContent.includes('pluse_math.lua'));
    assert(mathTab, 'pluse_math.lua tab exists');
    mathTab.click();
    assert.strictEqual(ew.__pluseGetDocument().path, 'src/pluse_math.lua');
    assert(cm.getDoc().includes('pluse_math.clamp'));
    assertCursorAligned(ew, ed, 1, 1);
    // switch back to main.lua for following tests
    assert.strictEqual(ew.__pluseOpenFile('main.lua'), true);
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('document export / set / get / insert bridge works', () => {
    const cm = ew.__pluseCm;
    ew.__pluseSetDocument('notes.md', '# Notes\nhello');
    assert.strictEqual(cm.getDoc(), '# Notes\nhello');
    assertCursorAligned(ew, ed, 1, 1);
    assert.strictEqual(ed.getElementById('editor-status-msg').textContent, 'Markdown');
    const got = ew.__pluseGetDocument();
    assert.strictEqual(got.path, 'notes.md');
    assert.strictEqual(got.content, '# Notes\nhello');
    const project = ew.PluseEditor.exportProject();
    assert.strictEqual(project.activeFile, 'notes.md');
    assert.strictEqual(project.files['notes.md'], '# Notes\nhello');
    assert(project.files['main.lua'].includes('love.load'), 'project export contains main.lua');
    // JSON language switches highlighting; comment uses // via wrapper
    ew.__pluseSetDocument('data.json', '{\n  "a": 1\n}\n');
    assert.strictEqual(ed.getElementById('editor-status-msg').textContent, 'JSON');
    cm.setSelection(3, 3, { focus: false });
    cm.toggleComment();
    assert(cm.getDoc().split('\n')[1].trimStart().startsWith('// '), 'JSON comment uses // prefix');
    // insert via bridge inserts at cursor (focus independent)
    ew.PluseEditor.insert('42');
    assert(cm.getDoc().includes('42'));
    const insertedMsg = embed.messages.filter((m) => m.type === 'insert').pop();
    assert(insertedMsg && insertedMsg.payload.length === 2, 'insert host notification');
    ed.getElementById('btn-save').click();
    ew.__pluseOpenFile('main.lua');
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('save button clears dirty state and persists workspace', async () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, 0, '-- save-test\n', 13, { focus: false });
    assert(ed.getElementById('save-state-label').textContent.includes('unsaved'));
    ed.getElementById('btn-save').click();
    assert.strictEqual(ed.getElementById('save-state-label').textContent, 'saved');
    assert(!ed.querySelector('.file-tab.active .dirty-dot'), 'tab dirty dot cleared');
    const stored = JSON.parse(ew.localStorage.getItem('pluse_studio_workspace_v2'));
    assert(stored.buffers['main.lua'].startsWith('-- save-test\n'));
    // revert via __pluseSetDocument for stable state
    ew.__pluseSetDocument('main.lua', DEFAULTS.main);
  });

  await test('embedded switchView is forced back to code', () => {
    ew.eval('switchView("run")');
    assert.strictEqual(ew.getComputedStyle(ed.getElementById('view-code')).display, 'flex');
    assert.strictEqual(ew.getComputedStyle(ed.getElementById('view-run')).display, 'none');
  });

  await test('quick line toolbar buttons operate on CM state', () => {
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, 'a = 1\nb = 2', 2, { focus: false });
    pointer(ew, ed.getElementById('btn-dup-line'), 'pointerdown');
    assert.strictEqual(cm.getDoc().split('\n').length, 3);
    pointer(ew, ed.getElementById('btn-del-line'), 'pointerdown');
    assert.strictEqual(cm.getDoc().split('\n').length, 2);
    pointer(ew, ed.getElementById('btn-comment'), 'pointerdown');
    assert(cm.getDoc().includes('-- '));
    pointer(ew, ed.getElementById('btn-outdent'), 'pointerdown');
    pointer(ew, ed.getElementById('btn-indent'), 'pointerdown');
    assertCursorAligned(ew, ed, cm.getCursorInfo().line, cm.getCursorInfo().col);
    ew.__pluseSetDocument('main.lua', DEFAULTS.main);
  });


  await test('Tokyo Night palette is vivid with distinct Lua token colors', () => {
    const css = Array.from(ed.querySelectorAll('style')).map((x) => x.textContent).join('\n');
    for (const token of ['--magenta: #ff79c6', '--blue: #82aaff', '--cyan: #89ddff', '--purple: #c792ea', '--love-api: #f78c6c', '--orange: #ff9e64', '--green: #a9dc76']) {
      assert(css.includes(token), 'palette includes ' + token);
    }
    const sample = [
      'local function love.draw(dt)',
      '  if self.x and true then',
      '    love.graphics.circle("fill", 12, 0.5)',
      '  end',
      '  -- comment',
      'end',
    ].join('\n');
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, sample, 0, { focus: false });
    const clsMap = new Map();
    ed.querySelectorAll('.cm-line span[class]').forEach((span) => {
      const cls = span.className.trim().split(/\s+/)[0];
      if (!clsMap.has(cls)) clsMap.set(cls, new Set());
      clsMap.get(cls).add(span.textContent);
    });
    const colors = new Set();
    for (const cls of clsMap.keys()) {
      const esc = cls.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const re = new RegExp('\\.' + esc + '\\s*\\{([^}]*)\\}', 'g');
      let m;
      while ((m = re.exec(css))) {
        if (m[1].includes('color:')) colors.add(m[1].match(/color:([^;]+)/)[1].trim());
      }
    }
    assert(colors.size >= 7, 'at least 7 distinct token colors, got ' + colors.size + ': ' + [...colors].join(', '));
    const tokenFor = (word) => {
      for (const [cls, words] of clsMap) if (words.has(word)) return cls;
      return null;
    };
    assert(tokenFor('local'), 'local highlighted');
    assert.strictEqual(tokenFor('local'), tokenFor('function'), 'declaration keywords share declaration color');
    assert.notStrictEqual(tokenFor('if'), tokenFor('local'), 'control vs declaration colors differ');
    assert.notStrictEqual(tokenFor('and'), tokenFor('if'), 'operator keyword vs control colors differ');
    assert.notStrictEqual(tokenFor('true'), tokenFor('12'), 'boolean vs number colors differ');
    assert(tokenFor('love.graphics.circle'), 'LÖVE API highlighted');
    assert(tokenFor('self.x'), 'self highlighted');
    assert(tokenFor('-- comment'), 'comment highlighted');
    cm.replaceRange(0, cm.getDoc().length, DEFAULTS.main, 0, { focus: false });
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('workspace folder open/move tree, guarded main.lua and reset starter', () => {
    const cm = ew.__pluseCm;
    assert.strictEqual(ew.__pluseDeletePath('main.lua').ok, false, 'main.lua protected by default');
    assert.strictEqual(ew.__pluseRenamePath('main.lua', 'entry.lua').ok, false, 'main.lua rename protected by default');
    assert(ew.PluseEditor.resetWorkspace, 'bridge exposes resetWorkspace');

    assert.strictEqual(ew.__pluseCreateFolder('assets').ok, true);
    assert.strictEqual(ew.__pluseCreateFile('assets/hero.lua', '-- hero\n').ok, true);
    let idx = ew.__pluseListWorkspace();
    assert(idx.folders.includes('assets'), 'assets folder listed');
    assert(idx.files.includes('assets/hero.lua'), 'nested file listed');
    assert.strictEqual(ew.__pluseRenamePath('assets', 'media').ok, true, 'folder tree moved');
    idx = ew.__pluseListWorkspace();
    assert(idx.folders.includes('media') && !idx.folders.includes('assets'), 'folder renamed');
    assert(idx.files.includes('media/hero.lua') && !idx.files.includes('assets/hero.lua'), 'child file moved with folder');
    assert.strictEqual(ew.__pluseRenamePath('media', 'media/inner').ok, false, 'cannot move folder into itself');
    assert.strictEqual(ew.__pluseRenamePath('media/hero.lua', 'main.lua').ok, false, 'cannot overwrite main.lua by moving');

    assert.strictEqual(ew.__pluseDeletePath('main.lua', true).ok, true, 'forced main.lua delete allowed after confirmation');
    assert(!ew.__pluseListWorkspace().files.includes('main.lua'), 'main.lua removed');
    assert.notStrictEqual(ew.__pluseGetDocument().path, 'main.lua', 'another file becomes active after deleting main.lua');
    const restored = ew.__pluseResetWorkspace();
    assert.strictEqual(restored.ok, true, 'reset restores starter');
    idx = ew.__pluseListWorkspace();
    assert(idx.files.includes('main.lua') && !idx.files.includes('media/hero.lua'), 'starter files restored, extras cleared');
    assert(!idx.folders.includes('media'), 'extra folders cleared');
    assert.strictEqual(cm.getDoc(), DEFAULTS.main, 'main.lua buffer restored');
    assertCursorAligned(ew, ed, 1, 1);
  });

  await test('default conf.lua uses LÖVE 12 top-level highdpi', () => {
    const m = sourceHtml.match(/"conf\.lua": \{[\s\S]*?code: `([\s\S]*?)`/);
    assert(m, 'default conf.lua present');
    assert(m[1].includes('t.highdpi = true'), 'LÖVE 12 t.highdpi');
    assert(!m[1].includes('t.window.highdpi'), 'no deprecated t.window.highdpi');
  });


  await test('multi-project create/switch/rename/delete keeps each main.lua isolated', () => {
    const initial = ew.__pluseListProjects();
    assert.strictEqual(initial.ok, true);
    assert.strictEqual(initial.projects.length, 1, 'starts with migrated default project');
    const defaultId = initial.activeId;

    // Create project A and edit its main.lua + add a file.
    const created = ew.__pluseCreateProject('Space Shooter');
    assert.strictEqual(created.ok, true, 'create project A');
    assert.strictEqual(ew.__pluseListProjects().activeName, 'Space Shooter');
    const projectA = created.id;
    const cm = ew.__pluseCm;
    cm.replaceRange(0, cm.getDoc().length, '-- space shooter main', 0, { focus: false });
    assert.strictEqual(ew.__pluseCreateFile('player.lua', '-- player').ok, true);
    assert.strictEqual(ew.__pluseExportProject().files['player.lua'], '-- player');
    assertCursorAligned(ew, ed, 1, 1);

    // Duplicate / invalid name rejected.
    assert.strictEqual(ew.__pluseCreateProject('space shooter').ok, false, 'duplicate name rejected');
    assert.strictEqual(ew.__pluseCreateProject('   ').ok, false, 'empty name rejected');

    // Create project B: fresh starter main.lua, no A files.
    const createdB = ew.__pluseCreateProject('Puzzle');
    assert.strictEqual(createdB.ok, true);
    const projectB = createdB.id;
    assert.strictEqual(cm.getDoc(), DEFAULTS.main, 'new project gets starter main.lua');
    assert.strictEqual(ew.__pluseListWorkspace().files.includes('player.lua'), false, 'no files from other project');
    cm.replaceRange(0, cm.getDoc().length, '-- puzzle main', 0, { focus: false });
    assert.strictEqual(cm.getDoc(), '-- puzzle main');

    // Switch back to A: edits and extra file restored.
    assert.strictEqual(ew.__pluseSwitchProject(projectA).ok, true);
    assert.strictEqual(cm.getDoc(), '-- space shooter main', 'project A main.lua restored');
    assert.strictEqual(ew.__pluseListWorkspace().files.includes('player.lua'), true, 'project A extra file restored');
    assertCursorAligned(ew, ed, 1, 1);

    // Rename B, switch, then delete B.
    assert.strictEqual(ew.__pluseRenameProject(projectB, 'Puzzle 2').ok, true);
    assert(ew.__pluseListProjects().projects.some((p) => p.id === projectB && p.name === 'Puzzle 2'), 'project renamed');
    assert.strictEqual(ew.__pluseSwitchProject(projectB).ok, true);
    assert.strictEqual(cm.getDoc(), '-- puzzle main', 'project B main.lua restored');
    assert.strictEqual(ew.__pluseDeleteProject(projectB).ok, true);
    assert(!ew.__pluseListProjects().projects.some((p) => p.id === projectB), 'project B deleted');
    assert.strictEqual(ew.__pluseListProjects().activeId, projectA, 'switches to remaining project');
    assert.strictEqual(cm.getDoc(), '-- space shooter main', 'active project remains intact');

    // Clean up: delete A and switch back to default starter project.
    assert.strictEqual(ew.__pluseDeleteProject(projectA).ok, true);
    assert.strictEqual(ew.__pluseSwitchProject(defaultId).ok, true);
    assert.strictEqual(ew.__pluseListProjects().projects.length, 1, 'cannot delete last project');
    assert.strictEqual(ew.__pluseDeleteProject(defaultId).ok, false, 'last project protected');
    assert.strictEqual(cm.getDoc(), DEFAULTS.main);
    assertCursorAligned(ew, ed, 1, 1);
    const projectMsgs = embed.messages.filter((m) => m.type === 'project');
    assert(projectMsgs.length >= 4, 'host notified of project changes');
  });

  await test('pagehide persists workspace and no lingering timers/errors', async () => {
    ew.dispatchEvent(new ew.Event('pagehide'));
    await new Promise((r) => setTimeout(r, 30));
    assert.deepStrictEqual(embed.errors, []);
  });

  // Standalone preview + run view smoke
  const stand = loadPage(fs.readFileSync(previewPath, 'utf8'), { embed: false });
  await new Promise((r) => setTimeout(r, 60));
  const sw = stand.window, sd = stand.document;
  await test('standalone preview boots full app and run view does not break editor', async () => {
    assert.deepStrictEqual(stand.errors, []);
    assert(!sd.getElementById('app-shell').classList.contains('embedded'));
    const cm = sw.__pluseCm;
    assertCursorAligned(sw, sd, 1, 1);
    sd.querySelector('.nav-btn[data-view="run"]').click();
    assert.strictEqual(sw.getComputedStyle(sd.getElementById('view-run')).display, 'flex');
    await new Promise((r) => setTimeout(r, 30));
    sd.querySelector('.nav-btn[data-view="code"]').click();
    assert.strictEqual(sw.getComputedStyle(sd.getElementById('view-code')).display, 'flex');
    cm.setSelection(2, 2, { focus: false });
    assertCursorAligned(sw, sd, 1, 3);
    // canvas tap works
    sd.getElementById('pluse-canvas').dispatchEvent(new sw.MouseEvent('pointerdown', { bubbles: true, clientX: 20, clientY: 20 }));
    assert.strictEqual(sd.getElementById('tap-readout').textContent, '1 ring');
    sw.__pluseSetDocument('main.lua', DEFAULTS.main);
  });

  // cleanup jsdom timers
  try { embed.window.close(); stand.window.close(); } catch {}

  console.log(`\n${passed} passed, ${failures.length} failed`);
  if (failures.length) {
    for (const f of failures) console.error('\n---', f.name, '---\n', f.e.stack || f.e);
    process.exit(1);
  }
  process.exit(0);
})();
