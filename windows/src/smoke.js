// `npm run smoke`: drives the real app with hidden windows and a temporary data folder,
// checks typing, menus and saving end to end, then exits (code 1 on any failure).
const fs = require('fs');

module.exports = async function smoke({ app, windows, boards, runCommand, stickerMenuTemplate, headingMenuTemplate, loadFonts, M, file }) {
  let failures = 0;
  const errors = [];
  const check = (label, ok) => {
    console.log(ok ? '  PASS' : '  FAIL', label);
    if (!ok) failures++;
  };
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const finish = () => {
    console.log(failures ? `\n${failures} smoke check(s) failed.` : '\nAll smoke checks passed.');
    app.exit(failures ? 1 : 0);
  };
  const timeout = setTimeout(() => { console.log('  FAIL smoke test timed out'); failures++; finish(); }, 30000);

  try {
    const [id] = [...windows.keys()];
    const win = windows.get(id);
    win.webContents.on('console-message', (_e, level, message) => { if (level >= 3) errors.push(message); });
    win.webContents.on('render-process-gone', () => errors.push('renderer crashed'));
    for (let i = 0; i < 100 && !(await win.webContents.executeJavaScript('document.body.dataset.ready === "1"')); i++) await wait(50);
    const js = (code) => win.webContents.executeJavaScript(code);

    console.log('Sticker window');
    check('sticker window loads and draws its lines', (await js('document.querySelectorAll(".line").length')) > 3);

    check('no row shows the word "null"', !(await js('document.querySelector("#lines").textContent')).includes('null'));

    console.log('Sticker name');
    const top = M.lineOrder(boards()[0])[0];
    await js('document.querySelector("#name").focus()');
    await js('__sticky.key("Enter")');
    check('Enter in the sticker name moves to the first heading', (await js('__sticky.active()')).id === top);
    await js('__sticky.key("ArrowUp")');
    check('↑ on the first line goes back to the sticker name', (await js('document.activeElement.id')) === 'name');
    await js('__sticky.key("ArrowDown")');
    check('↓ in the sticker name moves to the first heading', (await js('__sticky.active()')).id === top);

    console.log('Typing like a text editor');
    const first = M.lineOrder(boards()[0])[1];
    await js(`__sticky.focusLine(${JSON.stringify(first)})`);
    await js('__sticky.key("Enter")');
    let active = await js('__sticky.active()');
    const order = () => M.lineOrder(boards()[0]);
    await wait(50);
    check('Enter makes a new empty line right below and moves the cursor there',
      active.value === '' && active.id !== first);
    await js('__sticky.type("Ödev 3")');
    await js('__sticky.key("Enter")');
    await js('__sticky.key("Backspace")');
    active = await js('__sticky.active()');
    check('Backspace on an empty line deletes it and returns to the end of the line above',
      active.value === 'Ödev 3' && active.caret === 6);
    await js('document.activeElement.setSelectionRange(2, 2)');
    await js('__sticky.key("ArrowUp")');
    active = await js('__sticky.active()');
    check('↑ keeps the caret column', active.id === first && active.caret === 2);
    await js('__sticky.key("ArrowDown")');
    active = await js('__sticky.active()');
    check('↓ comes back to the same column', active.value === 'Ödev 3' && active.caret === 2);
    const typedId = active.id;
    await js('__sticky.key("Tab")');
    await wait(250);
    let found = M.locate(boards()[0], typedId);
    check('Tab makes it a subtask of the line above', found && found.parentList !== null);
    await js('__sticky.key("Tab", { shiftKey: true })');
    await wait(250);
    found = M.locate(boards()[0], typedId);
    check('Shift+Tab moves it back out', found && found.parentList === null);
    check('edits reach the main process', order().includes(typedId));

    console.log('Folding and long lines');
    await js(`__sticky.focusLine(${JSON.stringify(typedId)})`);
    await js('__sticky.key("Tab")');
    await wait(250);
    const parentId = M.locate(boards()[0], typedId).parentList[M.locate(boards()[0], typedId).parentIndex].id;
    await js(`document.querySelector('.row[data-task="${parentId}"] .fold').click()`);
    await wait(250);
    check('the fold arrow hides a task\'s subtasks', M.locate(boards()[0], parentId).task.collapsed
      && !(await js(`!!document.querySelector('.line[data-id="${typedId}"]')`)));
    check('a folded task shows how many subtasks it hides', (await js(`document.querySelector('.row[data-task="${parentId}"] .hint')?.textContent`)) === '1 subtask');
    await js(`document.querySelector('.row[data-task="${parentId}"] .fold').click()`);
    await wait(250);
    await js(`__sticky.focusLine(${JSON.stringify(typedId)})`);
    await js('__sticky.key("Tab", { shiftKey: true })');
    await wait(250);
    await js(`__sticky.focusLine(${JSON.stringify(first)})`);
    const heightBefore = await js('document.activeElement.getBoundingClientRect().height');
    await js('__sticky.type("Bu çok uzun bir görev başlığı; sticker dar olduğu için alt satıra kayması gerekiyor, sağdan taşmamalı")');
    await wait(100);
    const heightAfter = await js('document.activeElement.getBoundingClientRect().height');
    check('a long title wraps onto more lines', heightAfter > heightBefore * 1.5);
    await js('__sticky.type("satır\\nkırılması")');
    check('a line break in a title becomes a space', (await js('document.activeElement.value')) === 'satır kırılması');
    await js('__sticky.type("hızlı yazı"); __sticky.key("i", { ctrlKey: true })');
    await wait(300);
    check('typing right before a shortcut is kept', (await js('document.activeElement.value')) === 'hızlı yazı' && boards()[0].italic === true);

    console.log('Heading menu');
    const sections = () => boards()[0].sections;
    const choose = async (sectionId, label) => {
      const send = (action, target) => win.webContents.send('headingAction', action, target);
      headingMenuTemplate(id, sectionId, send).find((i) => i.label === label).click();
      await wait(200);
    };
    const [one, two] = sections().map((s) => s.id);
    await choose(one, 'Move Down');
    check('Move Down swaps a heading with the next one', sections()[0].id === two && sections()[1].id === one);
    await choose(one, 'Move Up');
    check('Move Up brings it back', sections()[0].id === one && sections()[1].id === two);
    const taskCount = sections()[1].items.length;
    await choose(two, 'Add Task');
    const added = sections()[1].items[taskCount];
    check('Add Task adds a line at the end and moves the cursor there', !!added && (await js('__sticky.active()')).id === added.id);
    await js(`document.querySelector('.row[data-task="${added.id}"] .check').click()`);
    await wait(200);
    await choose(two, 'Clear Completed');
    check('Clear Completed removes only the done tasks', sections()[1].items.length === taskCount);
    await js('document.querySelector("#addHeading").click()');
    await wait(200);
    const extra = sections()[2].id;
    await choose(extra, 'Delete Heading');
    check('Delete Heading removes the heading', sections().length === 2 && !M.findSection(boards()[0], extra));

    console.log('Menus and commands');
    await loadFonts(win);
    const fontItems = () => stickerMenuTemplate(id).find((m) => m.label === 'Font').submenu;
    const allFonts = fontItems().find((m) => m.label === 'All Fonts').submenu;
    check('the Font menu lists the installed fonts', allFonts.length > 0);
    const picked = allFonts[0].submenu[0];
    picked.click();
    await wait(200);
    check('picking an installed font changes the sticker', boards()[0].customFontName !== null
      && (await js('getComputedStyle(document.body).fontFamily')).includes(boards()[0].customFontName));
    check('only the picked font is checked', fontItems().filter((m) => m.checked && m.label === picked.label).length === 1
      && !fontItems().find((m) => m.label === 'System').checked);
    fontItems().find((m) => m.label === 'Serif').click();
    check('a built-in style replaces the picked font', boards()[0].customFontName === null && boards()[0].fontStyle === 'serif');
    let menusOk = true;
    for (const b of boards()) {
      try { require('electron').Menu.buildFromTemplate(stickerMenuTemplate(b.id)); } catch (err) { menusOk = false; errors.push(String(err)); }
    }
    check('every sticker menu builds', menusOk);
    runCommand('bold', id);
    runCommand('color', id, 'pink');
    runCommand('fontSize', id, 20);
    runCommand('smartSort', id);
    await wait(200);
    const b0 = boards()[0];
    check('Font and Color commands change the sticker', b0.bold && b0.color === 'pink' && b0.fontSize === 20);
    const homework = b0.sections[1].items.map((t) => t.title);
    check('Smart Sort orders Ödev 1 before Ödev 2', homework.indexOf('Ödev 1') < homework.indexOf('Ödev 2'));
    check('the window picked up the new style', (await js('getComputedStyle(document.body).fontWeight')) === '700'
      || (await js('document.body.classList.contains("bold")')));
    runCommand('collapse', id);
    await wait(200);
    check('Collapse shrinks the sticker to its title', win.getSize()[1] <= 46);
    runCommand('collapse', id);
    await wait(200);
    check('Expand brings the height back', win.getSize()[1] > 100);

    console.log('Stickers, text and saving');
    const before = boards().length;
    runCommand('newSticker');
    await wait(300);
    check('New Sticker opens a new sticker window', boards().length === before + 1 && windows.size === before + 1);
    const text = M.exportText(b0);
    const imported = M.parseText(text, 'x');
    check('export → import keeps every line', M.lineOrder(imported).length === M.lineOrder(b0).length);
    runCommand('hideSticker', boards()[boards().length - 1].id);
    await wait(200);
    check('Hide closes only that sticker', windows.size === before);
    app.emit('before-quit');
    const saved = JSON.parse(fs.readFileSync(file('boards.json'), 'utf8'));
    check('everything is saved to boards.json', saved.length === before + 1 && saved[0].bold === true);
    // What dropping a file on the sticker does: go to that file.
    await js('location.href = new URL("sticker.css", location.href).href; 0');
    await wait(200);
    check('a sticker window cannot be navigated away', win.webContents.getURL().includes('sticker.html'));
    check('no errors in the sticker window', errors.length === 0);
    if (errors.length) console.log(errors.join('\n'));
  } catch (err) {
    console.log('  FAIL', err && err.stack ? err.stack : err);
    failures++;
  }
  clearTimeout(timeout);
  finish();
};
