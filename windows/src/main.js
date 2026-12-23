// StickyTasks for Windows — main process: sticker windows, saving, menus, tray icon.
const { app, BrowserWindow, Menu, Tray, ipcMain, dialog, clipboard, screen, nativeImage } = require('electron');
const fs = require('fs');
const os = require('os');
const path = require('path');
const M = require('./model');

// `npm run smoke` starts the app with hidden windows and a throw-away data folder, runs the
// checks in smoke.js and exits — a full end-to-end test that never shows anything on screen.
const SMOKE = process.env.STICKYTASKS_SMOKE === '1';
if (SMOKE) app.setPath('userData', fs.mkdtempSync(path.join(os.tmpdir(), 'stickytasks-smoke-')));
else if (!app.requestSingleInstanceLock()) app.quit();

const COLLAPSED_HEIGHT = 44;
const OPACITIES = [1, 0.95, 0.85, 0.75, 0.6];

let boards = [];
let bounds = {}; // sticker id → {x, y, width, height}
let settings = { defaultAppearance: null };
const windows = new Map(); // sticker id → BrowserWindow
let tray = null;
let lastActive = null;
let copiedStyle = null;
let quitting = false;
let installedFonts = []; // font families, filled in by loadFonts
const levelBeforeFloat = new Map();

// ---- Saving ----------------------------------------------------------------

const file = (name) => path.join(app.getPath('userData'), name);

function readJSON(name, fallback) {
  try {
    return JSON.parse(fs.readFileSync(file(name), 'utf8'));
  } catch (err) {
    if (err.code !== 'ENOENT' && name === 'boards.json') keepAside(name);
    return fallback;
  }
}

/// Keeps an unreadable boards.json as a backup instead of overwriting it.
function keepAside(name) {
  try {
    fs.renameSync(file(name), file(`boards-backup-${Date.now()}.json`));
  } catch (err) {
    console.error('Could not back up', name, err.message);
  }
}

function writeJSON(name, value) {
  fs.mkdirSync(app.getPath('userData'), { recursive: true });
  const tmp = file(name + '.tmp');
  fs.writeFileSync(tmp, JSON.stringify(value, null, 2));
  fs.renameSync(tmp, file(name));
}

const isPlainObject = (v) => !!v && typeof v === 'object' && !Array.isArray(v);

function load() {
  const saved = readJSON('boards.json', null);
  if (saved !== null && !Array.isArray(saved)) keepAside('boards.json'); // valid JSON, but not a sticker list
  boards = Array.isArray(saved) ? saved.filter(isPlainObject).map(M.normalizeBoard) : M.sampleBoards();
  const savedBounds = readJSON('windows.json', {});
  bounds = isPlainObject(savedBounds) ? savedBounds : {};
  const savedSettings = readJSON('settings.json', {});
  if (isPlainObject(savedSettings)) Object.assign(settings, savedSettings);
  for (const b of boards) if (b.smartSort) M.applySmartSort(b);
  if (boards.length === 0) boards.push(newBoard());
  if (!boards.some((b) => b.stickyVisible)) boards[0].stickyVisible = true;
}

let saveTimer = null;
function scheduleSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, 400);
}
function saveNow() {
  clearTimeout(saveTimer);
  try {
    writeJSON('boards.json', boards);
    writeJSON('windows.json', bounds);
    writeJSON('settings.json', settings);
  } catch (err) {
    // Antivirus or a sync tool can hold the file for a moment on Windows; everything is
    // still in memory, so try again shortly instead of stopping the app with an error.
    console.error('Could not save:', err.message);
    if (!quitting) saveTimer = setTimeout(saveNow, 2000);
  }
}

// ---- Boards ----------------------------------------------------------------

const boardById = (id) => boards.find((b) => b.id === id);

function newBoard(template) {
  const board = template ? M.normalizeBoard(template) : M.defaultBoard();
  if (!template) {
    if (settings.defaultAppearance) M.copyAppearance(board, settings.defaultAppearance);
    else board.color = Object.keys(M.COLORS)[boards.length % 7];
    board.sections = [M.newSection('Heading')];
  }
  board.stickyVisible = true;
  board.createdAt = M.now2001();
  return board;
}

/// Changes a sticker from the main process (menus, tray) and tells its window.
function update(id, change) {
  const board = boardById(id);
  if (!board) return;
  change(board);
  if (board.smartSort) M.applySmartSort(board);
  changed(board, true);
}

function changed(board, notifyWindow) {
  scheduleSave();
  sync();
  const win = windows.get(board.id);
  if (win && notifyWindow) win.webContents.send('board', board);
  refreshTray();
}

// ---- Sticker windows -----------------------------------------------------------

function sync() {
  for (const [id, win] of windows) {
    const board = boardById(id);
    if (!board || !board.stickyVisible) {
      windows.delete(id);
      win.destroy();
    }
  }
  boards.forEach((board, index) => {
    if (!board.stickyVisible) return;
    const win = windows.get(board.id) || createWindow(board, index);
    applyWindowState(win, board);
  });
}

function defaultBounds(index) {
  const area = screen.getPrimaryDisplay().workArea;
  const col = index % 4;
  const row = Math.floor(index / 4);
  return { x: area.x + 24 + col * 380 + row * 30, y: area.y + 24 + row * 30, width: 360, height: 520 };
}

const APP_ID = 'com.mertcalik.stickytasks';

function createWindow(board, index) {
  const areas = screen.getAllDisplays().map((d) => d.workArea);
  const b = M.usableBounds(bounds[board.id], areas) || defaultBounds(index);
  const win = new BrowserWindow({
    ...b,
    minWidth: 220,
    minHeight: COLLAPSED_HEIGHT,
    frame: false,
    show: false,
    skipTaskbar: board.level !== 'normal',
    fullscreenable: false,
    backgroundColor: M.background(board),
    title: board.name || 'Untitled',
    icon: path.join(__dirname, '..', 'assets', 'icon.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.js'), contextIsolation: true, sandbox: true },
  });
  win.removeMenu();
  // Name the taskbar entry "StickyTasks" even when running from source, where the
  // program file itself carries the runtime's name.
  if (process.platform === 'win32') {
    win.setAppDetails({
      appId: APP_ID,
      relaunchDisplayName: 'StickyTasks',
      relaunchCommand: app.isPackaged ? `"${process.execPath}"` : `"${process.execPath}" "${app.getAppPath()}"`,
    });
  }
  // A sticker only ever shows sticker.html: a dropped file or a link must not replace it.
  win.webContents.on('will-navigate', (event) => event.preventDefault());
  win.webContents.setWindowOpenHandler(() => ({ action: 'deny' }));
  win.loadFile(path.join(__dirname, 'sticker.html'), { query: { id: board.id, smoke: SMOKE ? '1' : '0' } });
  if (!SMOKE) win.once('ready-to-show', () => win.showInactive());
  win.on('focus', () => { lastActive = board.id; });
  const remember = () => {
    if (!win.isDestroyed() && !win.isMinimized()) bounds[board.id] = win.getBounds();
    scheduleSave();
  };
  win.on('moved', remember);
  win.on('resized', remember);
  win.on('close', (event) => {
    if (quitting) return;
    // Closing a sticker hides it; it comes back from the tray menu.
    event.preventDefault();
    const current = boardById(board.id);
    if (current) {
      current.stickyVisible = false;
      changed(current, false);
    }
  });
  win.collapsedApplied = false;
  windows.set(board.id, win);
  return win;
}

function applyWindowState(win, board) {
  win.setTitle(board.name || 'Untitled');
  win.setOpacity(board.opacity);
  win.setAlwaysOnTop(board.level === 'floating');
  win.setSkipTaskbar(board.level !== 'normal');
  win.setBackgroundColor(M.background(board));
  const [width, height] = win.getSize();
  if (board.collapsedSticker && height > COLLAPSED_HEIGHT + 2) {
    board.expandedHeight = height;
    win.setMinimumSize(220, COLLAPSED_HEIGHT);
    win.setSize(width, COLLAPSED_HEIGHT);
  } else if (!board.collapsedSticker && height <= COLLAPSED_HEIGHT + 2) {
    win.setMinimumSize(220, 150);
    win.setSize(width, Math.round(board.expandedHeight || 400));
  } else if (!board.collapsedSticker) {
    win.setMinimumSize(220, 150);
  }
}

const activeId = () => {
  const focused = BrowserWindow.getFocusedWindow();
  for (const [id, win] of windows) if (win === focused) return id;
  if (lastActive && boardById(lastActive)?.stickyVisible) return lastActive;
  return boards.find((b) => b.stickyVisible)?.id;
};

function showAll() {
  boards.forEach((b) => { b.stickyVisible = true; });
  scheduleSave();
  sync();
  refreshTray();
  for (const win of windows.values()) win.show();
}

// ---- Commands (menus, tray, keyboard shortcuts) ----------------------------------------

function addSticker(board) {
  boards.push(board);
  changed(board, false);
  const win = windows.get(board.id);
  if (win && !SMOKE) {
    win.once('ready-to-show', () => { win.show(); win.focus(); });
  }
  return board.id;
}

async function exportText(id) {
  const board = boardById(id);
  if (!board) return;
  const { canceled, filePath } = await dialog.showSaveDialog(windows.get(id), {
    defaultPath: M.fileName(board.name),
    filters: [{ name: 'Markdown checklist', extensions: ['md'] }, { name: 'Text', extensions: ['txt'] }],
  });
  if (canceled || !filePath) return;
  try {
    fs.writeFileSync(filePath, M.exportText(board), 'utf8');
  } catch (err) {
    dialog.showErrorBox('Could not export the sticker', err.message);
  }
}

async function importText() {
  const { canceled, filePaths } = await dialog.showOpenDialog({
    message: 'Each file becomes a new sticker.',
    properties: ['openFile', 'multiSelections'],
    filters: [{ name: 'Text', extensions: ['md', 'txt', 'markdown'] }, { name: 'All files', extensions: ['*'] }],
  });
  if (canceled) return;
  for (const p of filePaths) {
    try {
      importSticker(fs.readFileSync(p, 'utf8'), path.parse(p).name);
    } catch (err) {
      dialog.showErrorBox(`Could not import ${path.basename(p)}`, err.message);
    }
  }
}

function importSticker(text, name) {
  const board = M.parseText(text, name);
  board.color = Object.keys(M.COLORS)[boards.length % 7];
  return addSticker(newBoard(board));
}

function place(id, where) {
  const win = windows.get(id);
  if (!win) return;
  const a = screen.getDisplayMatching(win.getBounds()).workArea;
  const w = Math.round(a.width / 2);
  const h = Math.round(a.height / 2);
  const frames = {
    fill: a,
    left: { x: a.x, y: a.y, width: w, height: a.height },
    right: { x: a.x + w, y: a.y, width: a.width - w, height: a.height },
    top: { x: a.x, y: a.y, width: a.width, height: h },
    bottom: { x: a.x, y: a.y + h, width: a.width, height: a.height - h },
    topLeft: { x: a.x, y: a.y, width: w, height: h },
    topRight: { x: a.x + w, y: a.y, width: a.width - w, height: h },
    bottomLeft: { x: a.x, y: a.y + h, width: w, height: a.height - h },
    bottomRight: { x: a.x + w, y: a.y + h, width: a.width - w, height: a.height - h },
  };
  if (where === 'center') win.center();
  else if (frames[where]) win.setBounds(frames[where]);
}

function arrange(order) {
  const rank = (b) => (b.customColor ? 100 : M.COLOR_ORDER.indexOf(b.color));
  const visible = boards.map((b, i) => [b, i]).filter(([b]) => b.stickyVisible);
  visible.sort(([a, ia], [b, ib]) => {
    if (order === 'color') return rank(a) - rank(b) || ia - ib;
    if (order === 'name') return a.name.localeCompare(b.name, undefined, { numeric: true }) || ia - ib;
    return a.createdAt - b.createdAt || ia - ib;
  });
  const area = screen.getPrimaryDisplay().workArea;
  const gap = 16;
  let x = area.x + gap;
  let y = area.y + gap;
  let rowHeight = 0;
  for (const [board] of visible) {
    const win = windows.get(board.id);
    if (!win) continue;
    const r = win.getBounds();
    if (x + r.width > area.x + area.width && x > area.x + gap) {
      x = area.x + gap;
      y += rowHeight + gap;
      rowHeight = 0;
    }
    win.setBounds({ x, y, width: r.width, height: r.height });
    x += r.width + gap;
    rowHeight = Math.max(rowHeight, r.height);
  }
}

/// Every action a menu item or shortcut can trigger, by name.
function runCommand(name, id = activeId(), arg) {
  const steps = (b, dir) => {
    const sizes = M.FONT_SIZES;
    b.fontSize = dir > 0 ? sizes.find((s) => s > b.fontSize) ?? b.fontSize
      : [...sizes].reverse().find((s) => s < b.fontSize) ?? b.fontSize;
  };
  const toggle = (key) => update(id, (b) => { b[key] = !b[key]; });
  switch (name) {
    case 'newSticker': return addSticker(newBoard());
    case 'newHeading': {
      const heading = M.newSection();
      update(id, (b) => b.sections.push(heading));
      windows.get(id)?.webContents.send('focus', heading.id);
      return;
    }
    case 'importText': return importText();
    case 'exportText': return exportText(id);
    case 'copyAsText': { const b = boardById(id); if (b) clipboard.writeText(M.exportText(b)); return; }
    case 'pasteAsSticker': {
      const text = clipboard.readText();
      if (text.trim()) importSticker(text, 'Pasted');
      return;
    }
    case 'hideSticker': return update(id, (b) => { b.stickyVisible = false; });
    case 'deleteSticker': {
      const b = boardById(id);
      if (!b) return;
      const answer = dialog.showMessageBoxSync(windows.get(id), {
        type: 'warning', buttons: ['Delete', 'Cancel'], defaultId: 1, cancelId: 1,
        message: `Delete “${b.name || 'this sticker'}”?`,
        detail: 'All headings and tasks on it will be deleted. Export it first if you want a copy.',
      });
      if (answer !== 0) return;
      boards = boards.filter((x) => x.id !== id);
      scheduleSave();
      sync();
      refreshTray();
      return;
    }
    case 'showAll': return showAll();
    case 'toggleSticky': return update(arg, (b) => { b.stickyVisible = !b.stickyVisible; });
    case 'hideDone': return toggle('hideDone');
    case 'showCheckboxes': return toggle('showCheckboxes');
    case 'smartSort': return toggle('smartSort');
    case 'clearCompleted': return update(id, M.clearCompleted);
    case 'fontStyle': return update(id, (b) => { b.fontStyle = arg; b.customFontName = null; });
    case 'customFont': return update(id, (b) => { b.customFontName = arg; });
    case 'bold': case 'italic': case 'underline': case 'strikethrough': case 'outline': return toggle(name);
    case 'bigger': return update(id, (b) => steps(b, 1));
    case 'smaller': return update(id, (b) => steps(b, -1));
    case 'fontSize': return update(id, (b) => { b.fontSize = arg; });
    case 'kern': return update(id, (b) => { b.kern = arg === 0 ? 0 : Math.max(-3, Math.min(10, b.kern + arg)); });
    case 'textColor': return update(id, (b) => { b.textColor = arg || null; });
    case 'color': return update(id, (b) => { b.color = arg; b.customColor = null; });
    case 'customColor': return update(id, (b) => { b.customColor = arg; });
    case 'customTextColor': return update(id, (b) => { b.textColor = arg; });
    case 'opacity': return update(id, (b) => { b.opacity = arg; });
    case 'translucent': return update(id, (b) => { b.opacity = b.opacity < 0.8 ? 0.95 : 0.6; });
    case 'level': return update(id, (b) => { b.level = arg; });
    case 'float': return update(id, (b) => {
      if (b.level === 'floating') { b.level = levelBeforeFloat.get(id) || 'desktop'; levelBeforeFloat.delete(id); }
      else { levelBeforeFloat.set(id, b.level); b.level = 'floating'; }
    });
    case 'collapse': return toggle('collapsedSticker');
    case 'minimize': return windows.get(id)?.minimize();
    case 'zoom': { const w = windows.get(id); if (w) w.isMaximized() ? w.unmaximize() : w.maximize(); return; }
    case 'place': return place(id, arg);
    case 'copyStyle': copiedStyle = { ...boardById(id) }; return;
    case 'pasteStyle': if (copiedStyle) update(id, (b) => M.copyAppearance(b, copiedStyle)); return;
    case 'useAsDefault': {
      const style = M.defaultBoard();
      M.copyAppearance(style, boardById(id));
      settings.defaultAppearance = style;
      scheduleSave();
      return;
    }
    case 'arrange': return arrange(arg);
    case 'bringAllToFront': for (const w of windows.values()) w.show(); return;
    case 'launchAtLogin':
      app.setLoginItemSettings({ openAtLogin: !app.getLoginItemSettings().openAtLogin });
      return refreshTray();
    case 'help': return showHelp(id);
    case 'quit': return app.quit();
    default: return;
  }
}

function showHelp(id) {
  dialog.showMessageBox(windows.get(id), {
    message: 'StickyTasks Help',
    detail: [
      '• Ctrl+N puts a new sticker on the desktop.',
      '• Type like in a text editor: Enter adds a line, Backspace on an empty line removes it, ↑/↓ move between lines.',
      '• Tab makes a line a subtask of the one above; Shift+Tab moves it back out.',
      '• Right-click a sticker\'s title (or click ⋯) for File, Edit, Font, Color and Window menus.',
      '• Right-click a heading or a task to add, move or delete it.',
      '• Hidden stickers come back from the tray icon.',
    ].join('\n'),
  });
}

// ---- Menus ---------------------------------------------------------------

/// Reads the installed fonts once, through a sticker window (Chromium lists them; Node can't).
async function loadFonts(win) {
  if (installedFonts.length) return;
  try {
    installedFonts = await win.webContents.executeJavaScript('queryLocalFonts().then((f) => f.map((x) => x.family))', true);
  } catch (err) {
    console.error('Could not list the installed fonts:', err.message); // the menu keeps the built-in styles
  }
}

function fontMenu(b) {
  // Checkbox items, not radio: a radio group always checks one, even when no item applies.
  const font = (name) => ({ label: name.replace(/&/g, '&&'), type: 'checkbox', checked: b.customFontName === name,
    click: () => runCommand('customFont', b.id, name) });
  const groups = M.fontGroups(installedFonts);
  return [
    ...(b.customFontName ? [font(b.customFontName)] : []),
    { label: 'All Fonts', enabled: groups.length > 0, submenu: groups.map(([letter, names]) => ({ label: letter, submenu: names.map(font) })) },
  ];
}

/// The sticker's menu (⋯ button / right-click), laid out like the Mac app's menu bar.
function stickerMenuTemplate(id) {
  const b = boardById(id);
  if (!b) return [];
  const cmd = (label, name, extra = {}) => ({ label, click: () => runCommand(name, id, extra.arg), ...extra });
  const check = (label, name, checked, extra = {}) => cmd(label, name, { type: 'checkbox', checked, ...extra });
  const radio = (label, name, arg, checked, extra = {}) => cmd(label, name, { type: 'radio', arg, checked, ...extra });
  const hint = (accelerator) => ({ accelerator, registerAccelerator: false });
  const inkPresets = [['Black', null], ['Dark Gray', '#48484A'], ['Navy', '#1F3A93'], ['Maroon', '#7A1F1F'], ['Forest', '#1E5E3A'], ['White', '#FFFFFF']];

  return [
    { label: 'File', submenu: [
      cmd('New Sticker', 'newSticker', hint('Ctrl+N')),
      cmd('New Heading', 'newHeading', hint('Ctrl+Shift+N')),
      { type: 'separator' },
      cmd('Import Text…', 'importText', hint('Ctrl+O')),
      cmd('Export Text…', 'exportText', hint('Ctrl+E')),
      { type: 'separator' },
      cmd('Copy as Text', 'copyAsText', hint('Ctrl+Alt+Shift+C')),
      cmd('New Sticker from Clipboard', 'pasteAsSticker', hint('Ctrl+Alt+Shift+V')),
      { type: 'separator' },
      cmd('Hide Sticker', 'hideSticker', hint('Ctrl+W')),
      cmd('Delete Sticker…', 'deleteSticker', hint('Ctrl+Shift+Backspace')),
    ] },
    { label: 'Edit', submenu: [
      { role: 'undo' }, { role: 'redo' }, { type: 'separator' },
      { role: 'cut' }, { role: 'copy' }, { role: 'paste' }, { role: 'selectAll' },
      { type: 'separator' },
      check('Show Checkboxes', 'showCheckboxes', b.showCheckboxes, hint('Ctrl+Shift+K')),
      check('Hide Completed', 'hideDone', b.hideDone, hint('Ctrl+Shift+H')),
      cmd('Clear Completed', 'clearCompleted'),
      { type: 'separator' },
      check('Smart Sort', 'smartSort', b.smartSort),
    ] },
    { label: 'Font', submenu: [
      ...Object.entries(M.FONT_STYLES).map(([key, f]) => check(f.label, 'fontStyle', !b.customFontName && b.fontStyle === key, { arg: key })),
      ...fontMenu(b),
      { type: 'separator' },
      check('Bold', 'bold', b.bold, hint('Ctrl+B')),
      check('Italic', 'italic', b.italic, hint('Ctrl+I')),
      check('Underline', 'underline', b.underline, hint('Ctrl+U')),
      check('Strikethrough', 'strikethrough', b.strikethrough),
      check('Outline', 'outline', b.outline),
      { type: 'separator' },
      cmd('Bigger', 'bigger', hint('Ctrl+=')),
      cmd('Smaller', 'smaller', hint('Ctrl+-')),
      { label: 'Size', submenu: M.FONT_SIZES.map((s) =>
        radio(`${s} pt  —  ${Math.round((s / M.BASE_FONT_SIZE) * 100)}%`, 'fontSize', s, b.fontSize === s)) },
      { label: 'Kern', submenu: [
        cmd('Use Default', 'kern', { arg: 0 }), cmd('Tighten', 'kern', { arg: -0.5 }), cmd('Loosen', 'kern', { arg: 0.5 }),
      ] },
      { type: 'separator' },
      { label: 'Text Color', submenu: [
        ...inkPresets.map(([label, hex]) => radio(label, 'textColor', hex, (b.textColor || null) === hex)),
        { type: 'separator' },
        { label: 'Custom…', click: () => windows.get(id)?.webContents.send('pickColor', 'text') },
      ] },
      { type: 'separator' },
      cmd('Copy Style', 'copyStyle', hint('Ctrl+Alt+C')),
      cmd('Paste Style', 'pasteStyle', { enabled: !!copiedStyle, ...hint('Ctrl+Alt+V') }),
    ] },
    { label: 'Color', submenu: [
      ...M.COLOR_ORDER.map((key, i) =>
        radio(M.COLOR_LABELS[key], 'color', key, !b.customColor && b.color === key, hint(`Ctrl+${i + 1}`))),
      { type: 'separator' },
      { label: 'Custom Color…', type: 'checkbox', checked: !!b.customColor,
        click: () => windows.get(id)?.webContents.send('pickColor', 'background') },
      { type: 'separator' },
      { label: 'Opacity', submenu: OPACITIES.map((o) => radio(`${Math.round(o * 100)}%`, 'opacity', o, b.opacity === o)) },
    ] },
    { label: 'Window', submenu: [
      cmd(b.collapsedSticker ? 'Expand' : 'Collapse', 'collapse', hint('Ctrl+M')),
      cmd('Minimize', 'minimize'),
      cmd('Zoom', 'zoom'),
      cmd('Fill', 'place', { arg: 'fill' }),
      cmd('Center', 'place', { arg: 'center' }),
      { label: 'Move & Resize', submenu: [
        ['Left Half', 'left'], ['Right Half', 'right'], ['Top Half', 'top'], ['Bottom Half', 'bottom'],
        ['Top Left Quarter', 'topLeft'], ['Top Right Quarter', 'topRight'],
        ['Bottom Left Quarter', 'bottomLeft'], ['Bottom Right Quarter', 'bottomRight'],
      ].map(([label, where]) => cmd(label, 'place', { arg: where })) },
      { type: 'separator' },
      check('Float on Top', 'float', b.level === 'floating', hint('Ctrl+Alt+F')),
      check('Translucent', 'translucent', b.opacity < 0.8, hint('Ctrl+Alt+T')),
      { label: 'Sticker Position', submenu: Object.entries(M.LEVELS).map(([key, label]) =>
        radio(label, 'level', key, b.level === key)) },
      cmd('Use as Default', 'useAsDefault'),
      { type: 'separator' },
      { label: 'Arrange By', submenu: [
        cmd('Color', 'arrange', { arg: 'color' }), cmd('Name', 'arrange', { arg: 'name' }),
        cmd('Date Created', 'arrange', { arg: 'created' }),
      ] },
      cmd('Bring All to Front', 'bringAllToFront'),
      cmd('Show All Stickers', 'showAll', hint('Ctrl+0')),
      { type: 'separator' },
      ...stickerList(),
    ] },
    { label: 'Help', submenu: [cmd('StickyTasks Help', 'help'), cmd(`Version ${app.getVersion()}`, 'none', { enabled: false })] },
  ];
}

function stickerList() {
  return [
    { label: 'Stickers', enabled: false },
    ...boards.map((b) => ({
      label: b.name || 'Untitled', type: 'checkbox', checked: b.stickyVisible,
      click: () => runCommand('toggleSticky', undefined, b.id),
    })),
  ];
}

function trayIcon() {
  // The tray also picks up tray@1.25x.png … tray@3x.png next to it for scaled displays.
  return nativeImage.createFromPath(path.join(__dirname, '..', 'assets', 'tray.png'));
}

function refreshTray() {
  if (!tray) return;
  tray.setContextMenu(Menu.buildFromTemplate([
    { label: 'New Sticker', click: () => runCommand('newSticker') },
    { label: 'Show All Stickers', click: () => runCommand('showAll') },
    { type: 'separator' },
    ...stickerList(),
    { type: 'separator' },
    { label: 'Import Text…', click: () => runCommand('importText') },
    // Only the installed app can start at login; from source this would register the bare runtime.
    { label: 'Launch at Login', type: 'checkbox', enabled: app.isPackaged, checked: app.getLoginItemSettings().openAtLogin,
      click: () => runCommand('launchAtLogin') },
    { type: 'separator' },
    { label: 'Quit StickyTasks', click: () => runCommand('quit') },
  ]));
}

// ---- Talking to the sticker windows ------------------------------------------------

ipcMain.handle('board:get', (_e, id) => boardById(id) || null);

// A window sends its whole sticker after every edit; the window already shows it.
ipcMain.on('board:save', (_e, board) => {
  const i = boards.findIndex((b) => b.id === board.id);
  if (i < 0) return;
  boards[i] = M.normalizeBoard(board);
  changed(boards[i], false);
});

ipcMain.on('command', (_e, name, id, arg) => runCommand(name, id, arg));

ipcMain.on('menu', async (event, id) => {
  const win = BrowserWindow.fromWebContents(event.sender);
  await loadFonts(win);
  if (win.isDestroyed()) return;
  Menu.buildFromTemplate(stickerMenuTemplate(id)).popup({ window: win });
});

ipcMain.on('rowMenu', (event, id, taskId) => {
  const win = BrowserWindow.fromWebContents(event.sender);
  const send = (action) => () => event.sender.send('rowAction', action, taskId);
  const found = boardById(id) && M.locate(boardById(id), taskId);
  const fold = found && found.task.children.length
    ? [{ label: found.task.collapsed ? 'Expand Subtasks' : 'Collapse Subtasks', click: send('fold') }, { type: 'separator' }]
    : [];
  Menu.buildFromTemplate([
    ...fold,
    { label: 'Add Subtask', click: send('addSubtask') },
    { label: 'Move Up', click: send('moveUp') },
    { label: 'Move Down', click: send('moveDown') },
    { type: 'separator' },
    { label: 'Delete', click: send('delete') },
  ]).popup({ window: win });
});

/// A heading's own menu, the same as on the Mac.
function headingMenuTemplate(id, sectionId, send) {
  const section = boardById(id) && M.findSection(boardById(id), sectionId);
  if (!section) return [];
  const item = (label, action) => ({ label, click: () => send(action, sectionId) });
  return [
    item('Add Task', 'addTask'),
    item('Clear Completed', 'clearCompleted'),
    { type: 'separator' },
    item('Move Up', 'moveUp'),
    item('Move Down', 'moveDown'),
    { type: 'separator' },
    { label: 'Delete Heading', click: () => {
      if (section.items.length && !confirmDeleteHeading(id, section)) return;
      send('delete', sectionId);
    } },
  ];
}

function confirmDeleteHeading(id, section) {
  return dialog.showMessageBoxSync(windows.get(id), {
    type: 'warning', buttons: ['Delete', 'Cancel'], defaultId: 1, cancelId: 1,
    message: `Delete ${section.title ? `“${section.title}”` : 'this heading'}?`,
    detail: 'All of its tasks will be deleted too.',
  }) === 0;
}

ipcMain.on('headingMenu', (event, id, sectionId) => {
  const win = BrowserWindow.fromWebContents(event.sender);
  const send = (action, target) => event.sender.send('headingAction', action, target);
  Menu.buildFromTemplate(headingMenuTemplate(id, sectionId, send)).popup({ window: win });
});

// ---- Start-up -------------------------------------------------------------------

app.on('second-instance', () => {
  const id = M.reopenTarget(boards, lastActive);
  if (id) update(id, (b) => { b.stickyVisible = true; });
  else for (const w of windows.values()) w.show();
});
app.on('before-quit', () => { quitting = true; saveNow(); });
app.on('window-all-closed', () => { /* stickers can all be hidden; keep running in the tray */ });

app.whenReady().then(() => {
  app.setAppUserModelId(APP_ID);
  load();
  if (!SMOKE) {
    tray = new Tray(trayIcon());
    tray.setToolTip('StickyTasks');
    tray.on('click', () => {
      // Opens just one sticker (the last used) when all are hidden; never all of them.
      const id = M.reopenTarget(boards, lastActive);
      if (id) update(id, (b) => { b.stickyVisible = true; });
      else for (const w of windows.values()) w.show();
    });
    refreshTray();
  }
  sync();
  if (SMOKE) {
    // Never hang: a smoke file that fails to load is a failed run.
    try {
      require('./smoke')({ app, windows, boards: () => boards, runCommand, stickerMenuTemplate, headingMenuTemplate, loadFonts, M, file });
    } catch (err) {
      console.log('  FAIL smoke test could not start:', err);
      app.exit(1);
    }
  }
});
