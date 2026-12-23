// StickyTasks data model and editing logic, shared by the main process (Node) and the
// sticker windows (browser). Mirrors the macOS app (Sources/main.swift) so both read the
// same boards.json and the same exported text.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.StickyModel = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  const uuid = () => globalThis.crypto.randomUUID().toUpperCase();
  // Foundation's Date encoding: seconds since 2001-01-01.
  const now2001 = () => Date.now() / 1000 - 978307200;

  const COLORS = {
    blue: '#B3EDFC', yellow: '#FFF7B3', pink: '#FFD1E3', green: '#C9F2C7',
    purple: '#DECFFF', orange: '#FFDBAD', gray: '#EDEDED',
  };
  const COLOR_LABELS = {
    yellow: 'Yellow', blue: 'Blue', green: 'Green', pink: 'Pink', purple: 'Purple', gray: 'Gray', orange: 'Orange',
  };
  // Color menu order and Ctrl+1…7, as in Stickies.
  const COLOR_ORDER = ['yellow', 'blue', 'green', 'pink', 'purple', 'gray', 'orange'];

  const FONT_STYLES = {
    system: { label: 'System', css: '"Segoe UI", system-ui, sans-serif' },
    rounded: { label: 'Rounded', css: '"Segoe UI Variable Display", "Arial Rounded MT Bold", "Segoe UI", sans-serif' },
    serif: { label: 'Serif', css: 'Georgia, "Times New Roman", serif' },
    mono: { label: 'Typewriter', css: 'Consolas, "Courier New", monospace' },
    marker: { label: 'Marker', css: '"Ink Free", "Segoe Print", cursive' },
    noteworthy: { label: 'Handwriting', css: '"Segoe Print", "Comic Sans MS", cursive' },
    chalkboard: { label: 'Chalkboard', css: '"Comic Sans MS", "Segoe Print", cursive' },
  };

  const LEVELS = { desktop: 'On Desktop', normal: 'Normal Window', floating: 'Float on Top' };
  const FONT_SIZES = [8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40, 48, 64];
  const BASE_FONT_SIZE = 13;

  function newTask(title = '', note = '', done = false, children = []) {
    return { id: uuid(), title, note, done, collapsed: false, children };
  }
  function newSection(title = '', items = []) {
    return { id: uuid(), title, collapsed: false, items };
  }

  function defaultBoard() {
    return {
      id: uuid(), name: 'New Sticker', color: 'yellow', customColor: null, textColor: null,
      fontStyle: 'system', customFontName: null, italic: false, bold: false, underline: false,
      strikethrough: false, outline: false, kern: 0, wide: false, showCheckboxes: true,
      collapsedSticker: false, expandedHeight: null, createdAt: now2001(), opacity: 0.95,
      fontSize: 13, hideDone: false, smartSort: false, stickyVisible: false, level: 'desktop',
      sections: [],
    };
  }

  function normalizeTask(t) {
    return {
      id: t.id || uuid(), title: oneLine(t.title || ''), note: t.note || '', done: !!t.done,
      collapsed: !!t.collapsed,
      children: Array.isArray(t.children) ? t.children.map(normalizeTask) : [],
    };
  }

  /// Titles wrap on screen but are one line of text: line breaks become spaces.
  const oneLine = (text) => text.replace(/\r\n|\r|\n/g, ' ');

  /// Number of subtasks under a task, at any depth.
  const descendantCount = (task) => task.children.reduce((n, c) => n + 1 + descendantCount(c), 0);

  /// Faint hint after a folded task's title, e.g. "3 subtasks"; null when not folded.
  function foldedHint(task) {
    const n = descendantCount(task);
    if (!task.collapsed || n === 0) return null;
    return n === 1 ? '1 subtask' : `${n} subtasks`;
  }

  /// Fills in anything missing so files from older versions (or the Mac app) load.
  function normalizeBoard(raw) {
    const d = defaultBoard();
    const b = Object.assign(d, raw || {});
    if (!COLORS[b.color]) b.color = d.color;
    if (!FONT_STYLES[b.fontStyle]) b.fontStyle = 'system';
    if (!LEVELS[b.level]) b.level = 'desktop';
    if (typeof b.customFontName !== 'string') b.customFontName = null;
    if (raw && raw.createdAt === undefined) b.createdAt = -63114076800; // distant past
    if (b.wide && !(raw && 'kern' in raw)) b.kern = b.fontSize * 0.12;
    b.wide = false;
    b.sections = (Array.isArray(b.sections) ? b.sections : []).map((s) => ({
      id: s.id || uuid(), title: s.title || '', collapsed: !!s.collapsed,
      items: Array.isArray(s.items) ? s.items.map(normalizeTask) : [],
    }));
    return b;
  }

  function background(board) {
    return board.customColor || COLORS[board.color] || COLORS.yellow;
  }

  // ---- Smart Sort ---------------------------------------------------------

  /// Numbers in a title, e.g. "Week 2 part 10" → [2, 10]; null when there are none.
  function numbersIn(title) {
    const found = title.match(/[0-9]+/g);
    return found ? found.map((n) => Number(n.slice(0, 18))) : null;
  }

  /// Letters of the title with each number replaced by "#", ignoring case, spaces and punctuation.
  function baseName(title) {
    let out = '';
    let inNumber = false;
    for (const ch of title.toLowerCase()) {
      if (ch >= '0' && ch <= '9') {
        if (!inNumber) out += '#';
        inNumber = true;
      } else {
        if (/\p{L}/u.test(ch)) out += ch;
        inNumber = false;
      }
    }
    return out;
  }

  function compareNumbers(a, b) {
    for (let i = 0; i < Math.min(a.length, b.length); i++) if (a[i] !== b[i]) return a[i] - b[i];
    return a.length - b.length;
  }

  /// Puts numbered siblings with the same name in number order; everything else stays put.
  function smartOrdered(items, title) {
    const groups = new Map();
    items.forEach((item, index) => {
      if (numbersIn(title(item))) {
        const key = baseName(title(item));
        if (!groups.has(key)) groups.set(key, []);
        groups.get(key).push(index);
      }
    });
    const result = items.slice();
    for (const slots of groups.values()) {
      if (slots.length < 2) continue;
      const sorted = slots.slice().sort((a, b) => {
        const c = compareNumbers(numbersIn(title(items[a])), numbersIn(title(items[b])));
        return c !== 0 ? c : a - b;
      });
      slots.forEach((slot, i) => { result[slot] = items[sorted[i]]; });
    }
    return result;
  }

  /// Sorts headings, tasks and subtasks in place. Returns true when anything moved.
  function applySmartSort(board) {
    const before = JSON.stringify(board.sections.map(ids));
    const sortItems = (items) => smartOrdered(items.map((t) => ({ ...t, children: sortItems(t.children) })), (t) => t.title);
    board.sections = smartOrdered(board.sections.map((s) => ({ ...s, items: sortItems(s.items) })), (s) => s.title);
    return JSON.stringify(board.sections.map(ids)) !== before;
  }
  function ids(node) {
    return [node.id, (node.items || node.children || []).map(ids)];
  }

  // ---- Lines (text-editor keys) --------------------------------------------

  /// Headings and visible tasks in reading order: the "lines" of a sticker.
  function lineOrder(board) {
    const out = [];
    const walk = (items) => {
      for (const t of items) {
        if (board.hideDone && t.done) continue;
        out.push(t.id);
        if (!t.collapsed) walk(t.children);
      }
    };
    for (const s of board.sections) {
      out.push(s.id);
      if (!s.collapsed) walk(s.items);
    }
    return out;
  }

  /// Finds a task: { task, list, index, parentList, parentIndex, section }.
  function locate(board, id) {
    const search = (list, section, parentList, parentIndex) => {
      for (let i = 0; i < list.length; i++) {
        if (list[i].id === id) return { task: list[i], list, index: i, parentList, parentIndex, section };
        const found = search(list[i].children, section, list, i);
        if (found) return found;
      }
      return null;
    };
    for (const s of board.sections) {
      const found = search(s.items, s, null, -1);
      if (found) return found;
    }
    return null;
  }

  function findSection(board, id) {
    return board.sections.find((s) => s.id === id) || null;
  }

  function lineTitle(board, id) {
    const s = findSection(board, id);
    if (s) return s.title;
    const t = locate(board, id);
    return t ? t.task.title : null;
  }

  function setLineTitle(board, id, title) {
    const s = findSection(board, id);
    if (s) { s.title = title; return; }
    const t = locate(board, id);
    if (t) t.task.title = title;
  }

  /// An empty line can go: a task without subtasks, or a heading without tasks.
  function canRemoveLine(board, id) {
    const s = findSection(board, id);
    if (s) return s.title === '' && s.items.length === 0;
    const t = locate(board, id);
    return !!t && t.task.title === '' && t.task.children.length === 0;
  }

  function removeLine(board, id) {
    const si = board.sections.findIndex((s) => s.id === id);
    if (si >= 0) { board.sections.splice(si, 1); return true; }
    const t = locate(board, id);
    if (!t) return false;
    t.list.splice(t.index, 1);
    return true;
  }

  /// Return: a new task right after a task, or at the top of a heading's tasks.
  function insertLineAfter(board, id) {
    const task = newTask();
    const s = findSection(board, id);
    if (s) {
      s.items.unshift(task);
      s.collapsed = false;
      return task.id;
    }
    const t = locate(board, id);
    if (!t) return null;
    t.list.splice(t.index + 1, 0, task);
    return task.id;
  }

  /// Tab: the task becomes the last subtask of the task above it.
  function indentTask(board, id) {
    const t = locate(board, id);
    if (!t || t.index === 0) return false;
    t.list.splice(t.index, 1);
    t.list[t.index - 1].children.push(t.task);
    t.list[t.index - 1].collapsed = false; // keep the moved line visible
    return true;
  }

  /// Shift+Tab: the subtask moves out to sit right after its parent.
  function outdentTask(board, id) {
    const t = locate(board, id);
    if (!t || !t.parentList) return false;
    t.list.splice(t.index, 1);
    t.parentList.splice(t.parentIndex + 1, 0, t.task);
    return true;
  }

  function moveTask(board, id, offset) {
    const t = locate(board, id);
    if (!t) return;
    const j = t.index + offset;
    if (j < 0 || j >= t.list.length) return;
    [t.list[t.index], t.list[j]] = [t.list[j], t.list[t.index]];
  }

  function moveSection(board, id, offset) {
    const i = board.sections.findIndex((s) => s.id === id);
    const j = i + offset;
    if (i < 0 || j < 0 || j >= board.sections.length) return;
    [board.sections[i], board.sections[j]] = [board.sections[j], board.sections[i]];
  }

  function setDone(task, done) {
    task.done = done;
    task.children.forEach((c) => setDone(c, done));
  }

  function clearSection(section) {
    const prune = (items) => items.filter((t) => !t.done).map((t) => ({ ...t, children: prune(t.children) }));
    section.items = prune(section.items);
  }

  function clearCompleted(board) {
    board.sections.forEach(clearSection);
  }

  /// Installed fonts for the Font menu, by first letter: [['A', ['Arial', …]], …]; others under "#".
  function fontGroups(families) {
    const groups = new Map();
    for (const name of [...new Set(families)].sort((a, b) => a.localeCompare(b))) {
      if (!name || name.startsWith('@')) continue; // "@…" are sideways copies for vertical text
      const first = name[0].normalize('NFD')[0].toUpperCase();
      const key = /\p{L}/u.test(first) ? first : '#';
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(name);
    }
    return [...groups];
  }

  /// Clicking the app/tray icon: open stickers come forward (null); if all are hidden, only
  /// the one used last comes back, not all of them.
  function reopenTarget(boards, lastActive) {
    if (boards.length === 0 || boards.some((b) => b.stickyVisible)) return null;
    return boards.some((b) => b.id === lastActive) ? lastActive : boards[0].id;
  }

  /// A saved window position is used only if enough of it is still on a screen to grab
  /// (the monitor it was on may be gone). `areas` are the displays' work areas.
  function usableBounds(saved, areas) {
    const ok = saved && ['x', 'y', 'width', 'height'].every((k) => Number.isFinite(saved[k]));
    if (!ok || saved.width < 1 || saved.height < 1) return null;
    const grabbable = areas.some((a) => {
      const overlapX = Math.min(saved.x + saved.width, a.x + a.width) - Math.max(saved.x, a.x);
      // The title strip (top 40 px) is what the sticker is dragged by.
      const overlapY = Math.min(saved.y + 40, a.y + a.height) - Math.max(saved.y, a.y);
      return overlapX >= 60 && overlapY >= 20;
    });
    return grabbable ? { x: saved.x, y: saved.y, width: saved.width, height: saved.height } : null;
  }

  /// ↑/↓ keep the caret column, remembering it across consecutive moves.
  function caretTarget(caret, length, sticky) {
    if (sticky != null && caret === Math.min(sticky, length)) return sticky;
    return caret;
  }
  const caretPlace = (column, length) => Math.min(Math.max(column, 0), length);

  // ---- Text export / import ------------------------------------------------

  const NOTE_SEPARATOR = ' — ';
  const escapeDash = (text) => text.replace(/—/g, '\\—');
  const unescapeDash = (text) => text.replace(/\\—/g, '—');

  function exportText(board) {
    const lines = [`# ${board.name}`];
    const add = (items, depth) => {
      for (const t of items) {
        let line = `${'  '.repeat(depth)}- [${t.done ? 'x' : ' '}] ${escapeDash(t.title)}`;
        if (t.note) line += NOTE_SEPARATOR + escapeDash(t.note);
        lines.push(line);
        add(t.children, depth + 1);
      }
    };
    for (const s of board.sections) {
      lines.push('', `## ${s.title}`);
      add(s.items, 0);
    }
    return lines.join('\n') + '\n';
  }

  /// Reads the export format back, and is lenient with plain lists.
  function parseText(text, fallbackName) {
    const board = normalizeBoard({ name: fallbackName });
    let named = false;
    const sections = [];
    const append = (task, depth, items) => {
      if (depth === 0 || items.length === 0) items.push(task);
      else append(task, depth - 1, items[items.length - 1].children);
    };
    for (const raw of text.split(/\r\n|\r|\n/)) {
      const line = raw.replace(/\t/g, '  ');
      const content = line.trim();
      if (!content) continue;
      const indent = line.length - line.trimStart().length;
      if (indent === 0 && content.startsWith('# ')) {
        if (!named) { board.name = content.slice(2).trim(); named = true; }
        continue;
      }
      if (indent === 0 && content.startsWith('##')) {
        sections.push(newSection(content.replace(/^#+/, '').trim()));
        continue;
      }
      let rest = content;
      let bulleted = false;
      for (const bullet of ['- ', '* ', '+ ', '• ']) {
        if (rest.startsWith(bullet)) { rest = rest.slice(bullet.length); bulleted = true; break; }
      }
      let done = false;
      for (const [mark, isDone] of [['[ ] ', false], ['[x] ', true], ['[X] ', true], ['☐ ', false], ['☑ ', true], ['✓ ', true], ['✅ ', true]]) {
        if (rest.startsWith(mark)) { rest = rest.slice(mark.length); done = isDone; bulleted = true; break; }
      }
      if (!bulleted && indent === 0 && rest.endsWith(':')) {
        sections.push(newSection(rest.slice(0, -1)));
        continue;
      }
      let title = rest;
      let note = '';
      const at = title.indexOf(NOTE_SEPARATOR);
      if (at >= 0) {
        note = title.slice(at + NOTE_SEPARATOR.length);
        title = title.slice(0, at);
      }
      if (sections.length === 0) sections.push(newSection('Notes'));
      append(newTask(unescapeDash(title), unescapeDash(note), done), Math.floor(indent / 2), sections[sections.length - 1].items);
    }
    board.sections = sections.length ? sections : [newSection('Heading')];
    return board;
  }

  /// A safe file name: characters Windows and macOS don't allow become "-".
  function fileName(name) {
    const cleaned = name.replace(/[\/\\:*?"<>|]/g, '-').trim();
    return (cleaned || 'Sticker') + '.md';
  }

  function copyAppearance(target, from) {
    for (const key of ['color', 'customColor', 'textColor', 'fontStyle', 'customFontName', 'italic', 'bold',
      'underline', 'strikethrough', 'outline', 'kern', 'showCheckboxes', 'opacity', 'fontSize', 'level']) {
      target[key] = from[key];
    }
  }

  function sampleBoards() {
    const welcome = normalizeBoard({
      name: 'Welcome', color: 'yellow', stickyVisible: true,
      sections: [
        newSection('Getting started', [
          newTask('Type a task, press Enter for the next line'),
          newTask('Tab makes a subtask, Shift+Tab moves it back'),
          newTask('Delete on an empty line removes it'),
          newTask('Right-click the title for fonts and colors', '⋯'),
        ]),
        newSection('Homework', [newTask('Ödev 2', '%20'), newTask('Ödev 1', '%10')]),
      ],
    });
    return [welcome];
  }

  return {
    uuid, now2001, COLORS, COLOR_LABELS, COLOR_ORDER, FONT_STYLES, LEVELS, FONT_SIZES, BASE_FONT_SIZE,
    newTask, newSection, defaultBoard, normalizeBoard, background,
    numbersIn, baseName, smartOrdered, applySmartSort,
    oneLine, descendantCount, foldedHint, reopenTarget, usableBounds,
    lineOrder, locate, findSection, lineTitle, setLineTitle, canRemoveLine, removeLine, insertLineAfter,
    indentTask, outdentTask, moveTask, moveSection, setDone, clearSection, clearCompleted, fontGroups, caretTarget, caretPlace,
    exportText, parseText, fileName, copyAppearance, sampleBoards,
  };
});
