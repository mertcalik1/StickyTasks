// The only bridge between a sticker window and the main process.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('sticky', {
  getBoard: (id) => ipcRenderer.invoke('board:get', id),
  save: (board) => ipcRenderer.send('board:save', board),
  command: (name, id, arg) => ipcRenderer.send('command', name, id, arg),
  showMenu: (id) => ipcRenderer.send('menu', id),
  rowMenu: (id, taskId) => ipcRenderer.send('rowMenu', id, taskId),
  onRowAction: (fn) => ipcRenderer.on('rowAction', (_e, action, taskId) => fn(action, taskId)),
  onBoard: (fn) => ipcRenderer.on('board', (_e, board) => fn(board)),
  onFocus: (fn) => ipcRenderer.on('focus', (_e, id) => fn(id)),
  onPickColor: (fn) => ipcRenderer.on('pickColor', (_e, kind) => fn(kind)),
});
