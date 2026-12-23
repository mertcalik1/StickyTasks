// Unit tests for the shared model: `npm test` (node --test).
const test = require('node:test');
const assert = require('node:assert');
const M = require('../src/model');

const titles = (list) => M.smartOrdered(list, (x) => x);

test('Smart Sort orders numbered names and leaves the rest', () => {
  assert.deepStrictEqual(titles(['Ödev 2', 'Midterm', 'Ödev 1', 'Final']), ['Ödev 1', 'Midterm', 'Ödev 2', 'Final']);
  assert.deepStrictEqual(titles(['Week 10', 'Week 2', 'Week 1']), ['Week 1', 'Week 2', 'Week 10']);
  assert.deepStrictEqual(titles(['(Grup) Ödev 2', '(Grup)Ödev 1 ']), ['(Grup)Ödev 1 ', '(Grup) Ödev 2']);
  assert.deepStrictEqual(titles(['Quiz 2', 'Ödev 1']), ['Quiz 2', 'Ödev 1']);
  assert.deepStrictEqual(titles(['Chapter 2.3', 'Chapter 2.1', 'Chapter 1.9']), ['Chapter 1.9', 'Chapter 2.1', 'Chapter 2.3']);
});

test('Smart Sort reaches headings and subtasks', () => {
  const b = M.normalizeBoard({ sections: [
    { title: 'Hafta 3', items: [] },
    { title: 'Hafta 1', items: [{ title: 'Soru 5' }, { title: 'Soru 2', children: [{ title: 'b 2' }, { title: 'b 1' }] }] },
  ] });
  assert.strictEqual(M.applySmartSort(b), true);
  assert.deepStrictEqual(b.sections.map((s) => s.title), ['Hafta 1', 'Hafta 3']);
  assert.deepStrictEqual(b.sections[0].items.map((t) => t.title), ['Soru 2', 'Soru 5']);
  assert.deepStrictEqual(b.sections[0].items[0].children.map((t) => t.title), ['b 1', 'b 2']);
  assert.strictEqual(M.applySmartSort(b), false);
});

const shape = (b) => b.sections.map((s) => {
  const out = [s.title];
  const walk = (items, d) => items.forEach((t) => { out.push(`${d}|${t.title}|${t.note}|${t.done}`); walk(t.children, d + 1); });
  walk(s.items, 0);
  return out;
});

test('text export and import round trip, including em dashes', () => {
  const b = M.normalizeBoard({ name: 'Dersler', sections: [
    { title: 'Notes — week 3', items: [
      { title: 'A — B' }, { title: 'Plan', note: 'x — y', done: true, children: [{ title: 'sub' }] }, { title: '[x] looks done' },
    ] },
  ] });
  const back = M.parseText(M.exportText(b), 'x');
  assert.strictEqual(back.name, 'Dersler');
  assert.deepStrictEqual(shape(back), shape(b));
});

test('plain text lists import sensibly', () => {
  const b = M.parseText('Groceries:\r\nmilk\r\n  2 litres\n* eggs — 12\n[x] bread\nWork:\n- email Ali', 'Pasted');
  assert.strictEqual(b.name, 'Pasted');
  assert.deepStrictEqual(shape(b), [
    ['Groceries', '0|milk||false', '1|2 litres||false', '0|eggs|12|false', '0|bread||true'],
    ['Work', '0|email Ali||false'],
  ]);
});

test('the Mac text format matches exactly', () => {
  const b = M.normalizeBoard({ name: 'X', sections: [{ title: 'H', items: [{ title: 'Midterm', note: '%25' }] }] });
  assert.strictEqual(M.exportText(b), '# X\n\n## H\n- [ ] Midterm — %25\n');
});

test('line editing: Enter, Backspace, Tab, Shift+Tab', () => {
  const b = M.normalizeBoard({ sections: [{ title: 'H', items: [{ title: 'A' }, { title: '', note: '%30' }, { title: 'C' }] }, { title: '' }] });
  const [h, a, empty, c] = M.lineOrder(b);
  assert.ok(M.canRemoveLine(b, empty), 'emptied task (even with a note) can go');
  assert.ok(!M.canRemoveLine(b, a));
  M.removeLine(b, empty);
  assert.deepStrictEqual(b.sections[0].items.map((t) => t.title), ['A', 'C']);
  const top = M.insertLineAfter(b, h);
  assert.strictEqual(b.sections[0].items[0].id, top, 'Enter on a heading adds at the top');
  const after = M.insertLineAfter(b, a);
  assert.strictEqual(b.sections[0].items[2].id, after, 'Enter on a task adds right below');
  M.removeLine(b, top); M.removeLine(b, after);
  assert.ok(M.indentTask(b, c));
  assert.deepStrictEqual(b.sections[0].items[0].children.map((t) => t.id), [c]);
  assert.ok(!M.indentTask(b, a), 'first line cannot indent');
  assert.ok(!M.canRemoveLine(b, a), 'parent with subtasks stays');
  assert.ok(M.outdentTask(b, c));
  assert.deepStrictEqual(b.sections[0].items.map((t) => t.id), [a, c]);
  assert.ok(M.canRemoveLine(b, b.sections[1].id), 'empty heading can go');
});

test('hidden completed tasks are skipped by the cursor', () => {
  const b = M.normalizeBoard({ hideDone: true, sections: [{ title: 'H', items: [{ title: 'a', done: true }, { title: 'b' }] }] });
  assert.strictEqual(M.lineOrder(b).length, 2);
});

test('caret column on ↑/↓', () => {
  let col = M.caretTarget(8, 10, null);
  assert.strictEqual(col, 8);
  assert.strictEqual(M.caretPlace(col, 3), 3);
  col = M.caretTarget(3, 3, col);
  assert.strictEqual(col, 8);
  assert.strictEqual(M.caretPlace(col, 12), 8);
  assert.strictEqual(M.caretTarget(1, 3, 8), 1);
});

test('boards.json from the Mac app loads', () => {
  const mac = JSON.parse('[{"id":"11111111-1111-1111-1111-111111111111","name":"Old","color":"blue","wide":true,"fontSize":13,"createdAt":783000000,"sections":[{"id":"22222222-2222-2222-2222-222222222222","title":"H","collapsed":false,"items":[{"id":"33333333-3333-3333-3333-333333333333","title":"t","note":"","done":true,"children":[]}]}]}]');
  const b = M.normalizeBoard(mac[0]);
  assert.strictEqual(b.name, 'Old');
  assert.ok(b.kern > 0, 'old Wide Spacing becomes kerning');
  assert.strictEqual(b.sections[0].items[0].done, true);
  assert.strictEqual(M.background(b), M.COLORS.blue);
});

test('export file names are safe on Windows', () => {
  assert.strictEqual(M.fileName('Proje/Ödev: 2*?'), 'Proje-Ödev- 2--.md');
  assert.strictEqual(M.fileName('  '), 'Sticker.md');
});

test('folding subtasks', () => {
  const b = M.normalizeBoard({ sections: [{ title: 'H', items: [
    { title: 'Ödevler', children: [{ title: 'Ödev 1', children: [{ title: 'a' }] }, { title: 'Ödev 2' }] },
    { title: 'Final' },
  ] }] });
  const parent = b.sections[0].items[0];
  assert.strictEqual(M.lineOrder(b).length, 6);
  assert.strictEqual(M.foldedHint(parent), null);
  parent.collapsed = true;
  assert.strictEqual(M.lineOrder(b).length, 3, 'folded subtasks are skipped by ↑/↓');
  assert.strictEqual(M.foldedHint(parent), '3 subtasks');
  const final = b.sections[0].items[1];
  M.indentTask(b, final.id);
  assert.strictEqual(parent.collapsed, false, 'Tab into a folded task unfolds it');
});

test('long titles stay one line of text', () => {
  assert.strictEqual(M.oneLine('a\nb\r\nc'), 'a b c');
  const b = M.normalizeBoard({ sections: [{ title: 'H', items: [{ title: 'x\ny' }] }] });
  assert.strictEqual(b.sections[0].items[0].title, 'x y');
});

test('clicking the app icon opens one sticker, not all', () => {
  const boards = [{ id: 'a', stickyVisible: false }, { id: 'b', stickyVisible: false }, { id: 'c', stickyVisible: false }];
  assert.strictEqual(M.reopenTarget(boards, 'c'), 'c');
  assert.strictEqual(M.reopenTarget(boards, null), 'a');
  assert.strictEqual(M.reopenTarget(boards, 'gone'), 'a');
  boards[1].stickyVisible = true;
  assert.strictEqual(M.reopenTarget(boards, 'c'), null, 'open stickers just come forward');
});

test('a saved window position off every screen is not used', () => {
  const screens = [{ x: 0, y: 0, width: 2560, height: 1392 }];
  const saved = { x: 100, y: 200, width: 360, height: 487 };
  assert.deepStrictEqual(M.usableBounds(saved, screens), saved);
  assert.deepStrictEqual(M.usableBounds({ ...saved, x: -5 }, screens), { ...saved, x: -5 });
  assert.strictEqual(M.usableBounds({ ...saved, x: 3000 }, screens), null); // on a monitor that is gone
  assert.strictEqual(M.usableBounds({ ...saved, y: 1390 }, screens), null); // title below the screen
  assert.strictEqual(M.usableBounds({ ...saved, x: -340 }, screens), null); // only a sliver left
  assert.deepStrictEqual(M.usableBounds({ ...saved, x: 3000 }, [...screens, { x: 2560, y: 0, width: 1920, height: 1040 }]), { ...saved, x: 3000 });
  for (const bad of [null, undefined, 'x', {}, { x: 'a', y: 0, width: 1, height: 1 }, { x: 0, y: 0, width: 0, height: 10 }]) {
    assert.strictEqual(M.usableBounds(bad, screens), null);
  }
});

test('heading menu: move and clear completed', () => {
  const b = M.normalizeBoard({ sections: [
    { title: 'A', items: [{ title: 'x', done: true }, { title: 'y', children: [{ title: 'z', done: true }] }] },
    { title: 'B', items: [{ title: 'w', done: true }] },
  ] });
  const [a, c] = b.sections;
  M.moveSection(b, a.id, -1); // already first: nothing happens
  assert.deepStrictEqual(b.sections.map((s) => s.title), ['A', 'B']);
  M.moveSection(b, a.id, 1);
  assert.deepStrictEqual(b.sections.map((s) => s.title), ['B', 'A']);
  M.moveSection(b, a.id, 1); // already last
  M.moveSection(b, 'gone', 1);
  assert.deepStrictEqual(b.sections.map((s) => s.title), ['B', 'A']);
  M.clearSection(a);
  assert.deepStrictEqual(a.items.map((t) => [t.title, t.children.length]), [['y', 0]]);
  assert.strictEqual(c.items.length, 1, 'other headings keep their done tasks');
});

test('installed fonts are grouped by first letter', () => {
  assert.deepStrictEqual(M.fontGroups(['Verdana', 'Arial', 'arial black', 'Arial', '@SimSun', '8514oem', 'Éclair', '']),
    [['#', ['8514oem']], ['A', ['Arial', 'arial black']], ['E', ['Éclair']], ['V', ['Verdana']]]);
});
