// One sticker window: draws the sticker and handles typing like a text editor.
'use strict';
const M = window.StickyModel;
const params = new URLSearchParams(location.search);
const boardId = params.get('id');

let board = null;
let stickyColumn = null; // ↑/↓ column memory
let stickyLine = null;

const $ = (sel) => document.querySelector(sel);
const linesEl = $('#lines');
const nameEl = $('#name');

// ---- Saving -------------------------------------------------------------------

let saveTimer = null;
function save(now = false) {
  clearTimeout(saveTimer);
  saveTimer = null;
  if (now) window.sticky.save(board);
  else saveTimer = setTimeout(() => { saveTimer = null; window.sticky.save(board); }, 150);
}

/// Sends typing that is still waiting to be saved. Called before anything that makes the main
/// process change this sticker, so its answer can't put back the text from before the typing.
function flushSave() {
  if (saveTimer) save(true);
}
const command = (name, arg) => { flushSave(); window.sticky.command(name, boardId, arg); };
const showMenu = () => { flushSave(); window.sticky.showMenu(boardId); };

// ---- Drawing ------------------------------------------------------------------

function applyStyle() {
  const root = document.documentElement.style;
  const font = M.FONT_STYLES[board.fontStyle] || M.FONT_STYLES.system;
  root.setProperty('--bg', M.background(board));
  root.setProperty('--ink', board.textColor || '#000');
  const custom = board.customFontName && String(board.customFontName).replace(/["\\]/g, '\\$&');
  root.setProperty('--font', custom ? `"${custom}", ${font.css}` : font.css);
  root.setProperty('--size', `${board.fontSize}px`);
  root.setProperty('--kern', `${board.kern}px`);
  root.setProperty('--indent', `${board.fontSize + 8}px`);
  const cls = document.body.classList;
  cls.toggle('bold', board.bold);
  cls.toggle('italic', board.italic);
  cls.toggle('underline', board.underline);
  cls.toggle('strike', board.strikethrough);
  cls.toggle('outline', board.outline);
  cls.toggle('plain', !board.showCheckboxes);
  $('#sticker').classList.toggle('collapsed', board.collapsedSticker);
  $('#collapse').textContent = board.collapsedSticker ? '⌄' : '⌃';
  $('#collapse').title = board.collapsedSticker ? 'Expand sticker (Ctrl+M)' : 'Collapse to title (Ctrl+M)';
  if (document.activeElement !== nameEl) nameEl.value = board.name;
  document.title = board.name || 'Untitled';
}

function el(tag, props = {}, children = []) {
  const node = document.createElement(tag);
  Object.assign(node, props);
  for (const child of children) if (child) node.append(child);
  return node;
}

function taskRow(task, depth) {
  const done = board.showCheckboxes && task.done;
  const wrap = el('div', { className: 'task' });
  const row = el('div', { className: 'row' });
  row.dataset.task = task.id;
  if (board.showCheckboxes) {
    const check = el('button', { className: 'check' + (task.done ? ' done' : ''), textContent: task.done ? '☑' : '☐', tabIndex: -1 });
    check.dataset.action = 'toggle';
    row.append(check);
  }
  // A one-row textarea that grows with its text, so long titles wrap instead of scrolling away.
  const title = el('textarea', { className: 'line title' + (done ? ' done-text' : ''), value: task.title, placeholder: board.showCheckboxes ? 'Task' : '', spellcheck: false, rows: 1 });
  title.dataset.id = task.id;
  if (task.children.length) {
    const fold = el('button', { className: 'fold', textContent: '▾', title: task.collapsed ? 'Show subtasks' : 'Hide subtasks', tabIndex: -1 });
    fold.dataset.action = 'fold';
    if (task.collapsed) fold.classList.add('folded');
    row.prepend(fold);
  }
  const hint = M.foldedHint(task);
  const add = el('button', { className: 'add add-child', textContent: '+', title: 'Add subtask (or Tab in the line below)', tabIndex: -1 });
  add.dataset.action = 'addChild';
  const note = el('input', { className: 'note', value: task.note, spellcheck: false });
  note.dataset.note = task.id;
  note.addEventListener('mouseenter', () => { note.placeholder = 'note'; });
  note.addEventListener('mouseleave', () => { note.placeholder = ''; });
  row.append(title);
  // `append(null)` would draw the word "null", so the hint is only added when there is one.
  if (hint) row.append(el('span', { className: 'hint', textContent: hint }));
  row.append(add, note);
  wrap.append(row);
  const visible = task.collapsed ? [] : task.children.filter((c) => !(board.hideDone && c.done));
  if (visible.length) {
    const kids = el('div', { className: 'children' });
    for (const child of visible) kids.append(taskRow(child, depth + 1));
    wrap.append(kids);
  }
  return wrap;
}

function render(focusId = null, caret = null) {
  applyStyle();
  const frag = document.createDocumentFragment();
  for (const section of board.sections) {
    const sec = el('div', { className: 'section' + (section.collapsed ? ' closed' : '') });
    const head = el('div', { className: 'row' });
    head.dataset.section = section.id;
    const chevron = el('button', { className: 'chevron', textContent: '▾', tabIndex: -1 });
    chevron.dataset.action = 'collapseSection';
    const heading = el('textarea', { className: 'line heading', value: section.title, placeholder: 'Heading', spellcheck: false, rows: 1 });
    heading.dataset.id = section.id;
    const add = el('button', { className: 'add', textContent: '+', title: 'Add task', tabIndex: -1 });
    add.dataset.action = 'addTask';
    const more = el('button', { className: 'add', textContent: '⋯', title: 'Heading menu (or right-click)', tabIndex: -1 });
    more.dataset.action = 'headingMenu';
    head.append(chevron, heading, add, more);
    sec.append(head);
    if (!section.collapsed) {
      const items = el('div', { className: 'items' });
      for (const task of section.items) if (!(board.hideDone && task.done)) items.append(taskRow(task, 0));
      sec.append(items);
    }
    frag.append(sec);
  }
  const addHeading = el('button', { id: 'addHeading', textContent: '+  Add Heading', tabIndex: -1 });
  frag.append(addHeading);
  linesEl.replaceChildren(frag);
  if (focusId) focusLine(focusId, caret);
}

/// Puts the cursor in a line; caret null = end of the line.
function focusLine(id, caret = null) {
  const input = linesEl.querySelector(`.line[data-id="${id}"]`);
  if (!input) return false;
  input.focus();
  const at = M.caretPlace(caret == null ? input.value.length : caret, input.value.length);
  input.setSelectionRange(at, at);
  input.scrollIntoView({ block: 'nearest' });
  return true;
}

/// Keeps the cursor where it is across a redraw.
function rerenderKeepingFocus() {
  const active = document.activeElement;
  if (active && active.dataset && active.dataset.id) render(active.dataset.id, active.selectionStart);
  else if (active && active.dataset && active.dataset.note) {
    const id = active.dataset.note;
    const caret = active.selectionStart;
    render();
    const note = linesEl.querySelector(`input.note[data-note="${id}"]`);
    if (note) { note.focus(); note.setSelectionRange(caret, caret); }
  } else render();
}

// ---- Editing ------------------------------------------------------------------

/// Smart Sort runs when the cursor leaves a line, never while typing in it.
function sortAfterLeaving() {
  if (board.smartSort && M.applySmartSort(board)) {
    save();
    return true;
  }
  return false;
}

linesEl.addEventListener('input', (e) => {
  const t = e.target;
  if (t.dataset.id) {
    if (/[\r\n]/.test(t.value)) {
      const caret = t.selectionStart;
      t.value = M.oneLine(t.value);
      t.setSelectionRange(caret, caret);
    }
    M.setLineTitle(board, t.dataset.id, t.value);
  }
  else if (t.dataset.note) {
    const found = M.locate(board, t.dataset.note);
    if (found) found.task.note = t.value;
  }
  save();
});

nameEl.addEventListener('input', () => { board.name = nameEl.value; document.title = board.name || 'Untitled'; save(); });

// Enter or ↓ in the sticker's name goes to the first line below; an empty sticker gets its
// first heading, so a new sticker can be filled in without the mouse.
nameEl.addEventListener('keydown', (e) => {
  if (e.isComposing || e.ctrlKey || e.metaKey || e.altKey || e.shiftKey) return;
  if (e.key !== 'Enter' && e.key !== 'ArrowDown') return;
  if (board.collapsedSticker) return;
  e.preventDefault();
  const first = M.lineOrder(board)[0];
  if (first) return focusLine(first);
  const section = M.newSection();
  board.sections.push(section);
  render(section.id);
  save(true);
});

linesEl.addEventListener('focusout', (e) => {
  if (!e.target.dataset || !e.target.dataset.id) return;
  setTimeout(() => { if (sortAfterLeaving()) rerenderKeepingFocus(); }, 0);
});

linesEl.addEventListener('keydown', (e) => {
  const input = e.target;
  const id = input.dataset && input.dataset.id;
  if (!id || e.isComposing) return;
  const plain = !e.ctrlKey && !e.metaKey && !e.altKey;
  const order = M.lineOrder(board);
  const position = order.indexOf(id);

  if (e.key !== 'ArrowUp' && e.key !== 'ArrowDown') stickyLine = null;

  if (e.key === 'Enter' && plain) {
    e.preventDefault();
    sortAfterLeaving();
    const newId = M.insertLineAfter(board, id);
    render(newId);
    save(true);
  } else if (e.key === 'Backspace' && plain && !e.shiftKey && input.value === '' && M.canRemoveLine(board, id)) {
    e.preventDefault();
    const previous = position > 0 ? order[position - 1] : null;
    M.removeLine(board, id);
    render(previous, null);
    save(true);
  } else if ((e.key === 'ArrowUp' || e.key === 'ArrowDown') && plain && !e.shiftKey) {
    const target = order[position + (e.key === 'ArrowUp' ? -1 : 1)];
    if (!target && e.key === 'ArrowUp' && position === 0) {
      // ↑ on the first line goes back up to the sticker's name.
      e.preventDefault();
      nameEl.focus();
      nameEl.setSelectionRange(nameEl.value.length, nameEl.value.length);
      if (sortAfterLeaving()) render();
      return;
    }
    if (!target) return;
    e.preventDefault();
    const column = M.caretTarget(input.selectionStart, input.value.length, stickyLine === id ? stickyColumn : null);
    stickyColumn = column;
    stickyLine = target;
    if (sortAfterLeaving()) render(target, column);
    else focusLine(target, column);
  } else if (e.key === 'Tab' && !e.ctrlKey && !e.metaKey && !e.altKey) {
    e.preventDefault();
    if (!M.locate(board, id)) return;
    const caret = input.selectionStart;
    const moved = e.shiftKey ? M.outdentTask(board, id) : M.indentTask(board, id);
    if (moved) {
      render(id, caret);
      save(true);
    }
  }
});

linesEl.addEventListener('click', (e) => {
  const button = e.target.closest('button');
  if (!button) return;
  if (button.id === 'addHeading') {
    const section = M.newSection();
    board.sections.push(section);
    render(section.id);
    return save(true);
  }
  const action = button.dataset.action;
  const taskId = button.closest('.row')?.dataset.task;
  const sectionId = button.closest('.row')?.dataset.section;
  if (action === 'toggle') {
    const found = M.locate(board, taskId);
    if (found) M.setDone(found.task, !found.task.done);
    rerenderKeepingFocus();
  } else if (action === 'addChild') {
    const found = M.locate(board, taskId);
    const child = M.newTask();
    found.task.collapsed = false;
    found.task.children.push(child);
    render(child.id);
  } else if (action === 'fold') {
    const found = M.locate(board, taskId);
    const active = document.activeElement && document.activeElement.dataset.id;
    found.task.collapsed = !found.task.collapsed;
    // Folding away the line with the cursor moves the cursor up to this task.
    const hidden = found.task.collapsed && active && active !== taskId && M.locate({ sections: [{ items: [found.task] }] }, active);
    if (hidden) render(taskId); else rerenderKeepingFocus();
  } else if (action === 'collapseSection') {
    const section = M.findSection(board, sectionId);
    section.collapsed = !section.collapsed;
    rerenderKeepingFocus();
  } else if (action === 'addTask') {
    addTask(M.findSection(board, sectionId));
  } else if (action === 'headingMenu') {
    return showHeadingMenu(sectionId);
  } else return;
  save(true);
});

function addTask(section) {
  const task = M.newTask();
  section.items.push(task);
  section.collapsed = false;
  render(task.id);
}

const showHeadingMenu = (sectionId) => { flushSave(); window.sticky.headingMenu(boardId, sectionId); };

// Right-click a task or a heading for its own small menu; anywhere else for the sticker menu.
document.addEventListener('contextmenu', (e) => {
  e.preventDefault();
  const row = e.target.closest('.row');
  if (row && row.dataset.task) { flushSave(); window.sticky.rowMenu(boardId, row.dataset.task); }
  else if (row && row.dataset.section) showHeadingMenu(row.dataset.section);
  else showMenu();
});

window.sticky.onRowAction((action, taskId) => {
  const found = M.locate(board, taskId);
  if (!found) return;
  if (action === 'fold') {
    found.task.collapsed = !found.task.collapsed;
    rerenderKeepingFocus();
  } else if (action === 'addSubtask') {
    const child = M.newTask();
    found.task.collapsed = false;
    found.task.children.push(child);
    render(child.id);
  } else if (action === 'moveUp' || action === 'moveDown') {
    M.moveTask(board, taskId, action === 'moveUp' ? -1 : 1);
    rerenderKeepingFocus();
  } else if (action === 'delete') {
    M.removeLine(board, taskId);
    rerenderKeepingFocus();
  }
  save(true);
});

window.sticky.onHeadingAction((action, sectionId) => {
  const section = M.findSection(board, sectionId);
  if (!section) return;
  if (action === 'addTask') addTask(section);
  else {
    if (action === 'clearCompleted') M.clearSection(section);
    else if (action === 'moveUp' || action === 'moveDown') M.moveSection(board, sectionId, action === 'moveUp' ? -1 : 1);
    else if (action === 'delete') M.removeLine(board, sectionId);
    rerenderKeepingFocus();
  }
  save(true);
});

// ---- Header buttons, shortcuts, colors -----------------------------------------

$('#menu').addEventListener('click', showMenu);
$('#close').addEventListener('click', () => command('hideSticker'));
$('#collapse').addEventListener('click', () => command('collapse'));

const SHORTCUTS = {
  'ctrl+n': 'newSticker', 'ctrl+shift+n': 'newHeading', 'ctrl+o': 'importText', 'ctrl+e': 'exportText',
  'ctrl+w': 'hideSticker', 'ctrl+shift+backspace': 'deleteSticker', 'ctrl+b': 'bold', 'ctrl+i': 'italic',
  'ctrl+u': 'underline', 'ctrl+=': 'bigger', 'ctrl++': 'bigger', 'ctrl+shift++': 'bigger', 'ctrl+-': 'smaller',
  'ctrl+m': 'collapse', 'ctrl+0': 'showAll', 'ctrl+shift+k': 'showCheckboxes', 'ctrl+shift+h': 'hideDone',
  'ctrl+alt+f': 'float', 'ctrl+alt+t': 'translucent', 'ctrl+alt+c': 'copyStyle', 'ctrl+alt+v': 'pasteStyle',
  'ctrl+alt+shift+c': 'copyAsText', 'ctrl+alt+shift+v': 'pasteAsSticker',
};

document.addEventListener('keydown', (e) => {
  if (!e.ctrlKey && !e.metaKey) return;
  const key = e.key.length === 1 ? e.key.toLowerCase() : e.key.toLowerCase();
  const combo = ['ctrl', e.altKey && 'alt', e.shiftKey && 'shift', key].filter(Boolean).join('+');
  if (/^ctrl\+[1-7]$/.test(combo)) {
    e.preventDefault();
    return command('color', M.COLOR_ORDER[Number(key) - 1]);
  }
  const name = SHORTCUTS[combo];
  if (!name) return;
  e.preventDefault();
  command(name);
}, true);

const picker = $('#colorPicker');
let pickerKind = null;
window.sticky.onPickColor((kind) => {
  pickerKind = kind;
  picker.value = kind === 'text' ? (board.textColor || '#000000') : M.background(board);
  picker.click();
});
picker.addEventListener('input', () => {
  const hex = picker.value.toUpperCase();
  command(pickerKind === 'text' ? 'customTextColor' : 'customColor', hex);
});

// ---- Start ----------------------------------------------------------------------

window.sticky.onBoard((updated) => {
  board = updated;
  rerenderKeepingFocus();
});
window.sticky.onFocus((id) => focusLine(id));

window.sticky.getBoard(boardId).then((b) => {
  board = b;
  render();
  document.body.dataset.ready = '1';
});

// Hooks for `npm run smoke` (only in that mode).
if (params.get('smoke') === '1') {
  window.__sticky = {
    board: () => board,
    focusLine,
    key(key, opts = {}) {
      const target = document.activeElement;
      const event = new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true, ...opts });
      target.dispatchEvent(event);
      return event.defaultPrevented;
    },
    type(text) {
      const target = document.activeElement;
      target.value = text;
      target.dispatchEvent(new Event('input', { bubbles: true }));
    },
    active() {
      const a = document.activeElement;
      return { id: a && a.dataset.id, value: a && a.value, caret: a && a.selectionStart };
    },
  };
}
