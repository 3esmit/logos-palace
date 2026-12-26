'use strict';
const { app, BrowserWindow, Menu, dialog, session } = require('electron');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { parse, origin } = require('./invite.js');

const home = path.join(__dirname, 'home.html');
const local = new Set(['home.html', 'home.css', 'home.js', 'invite.js', 'assets/icon.png']
  .map(name => pathToFileURL(path.join(__dirname, name)).href));
let win;

async function anotherInvite() {
  if (!win || win.isDestroyed()) return openWindow();
  if (win.webContents.getURL() === pathToFileURL(home).href) return;
  const choice = await dialog.showMessageBox(win, {
    type: 'question', message: 'Voltar aos convites?',
    detail: 'Se você for o anfitrião, todos serão desconectados.',
    buttons: ['Cancelar', 'Sair da sala'], defaultId: 0, cancelId: 0,
  });
  if (choice.response === 1 && win) await win.loadFile(home);
}

function openWindow() {
  const settings = session.fromPartition('palace-direct');
  settings.setPermissionRequestHandler((contents, permission, callback) => {
    callback(permission === 'clipboard-sanitized-write' && !!parse(contents?.getURL()));
  });
  settings.setPermissionCheckHandler((contents, permission, requestingOrigin) =>
    permission === 'clipboard-sanitized-write' && requestingOrigin === origin && !!parse(contents?.getURL()));
  settings.on('will-download', event => event.preventDefault());
  settings.webRequest.onBeforeRequest((details, callback) => {
    const {url, method, resourceType} = details;
    const page = method === 'GET' && resourceType === 'mainFrame' &&
      (url === origin + '/' || !!parse(url));
    const signal = method === 'POST' && url === origin + '/signal';
    callback({cancel: !(page || signal || local.has(url))});
  });

  win = new BrowserWindow({
    title: 'Palace Direto', width: 1160, height: 810, minWidth: 680, minHeight: 560,
    backgroundColor: '#19182e', icon: path.join(__dirname, 'assets/icon.png'),
    webPreferences: {
      session: settings, nodeIntegration: false, contextIsolation: true,
      sandbox: true, webSecurity: true, webviewTag: false,
      devTools: !app.isPackaged, spellcheck: false, navigateOnDragDrop: false,
    },
  });
  const view = win.webContents;
  view.setWindowOpenHandler(() => ({action: 'deny'}));
  view.on('will-navigate', (event, url) => {
    if (!parse(url)) event.preventDefault();
  });
  view.on('will-redirect', event => event.preventDefault());
  view.on('will-attach-webview', event => event.preventDefault());
  view.on('did-fail-load', (event, code, description, url, mainFrame) => {
    if (!mainFrame || code === -3 || !url.startsWith(origin + '/')) return;
    win.loadFile(home);
    dialog.showMessageBox(win, {
      type: 'warning', message: 'Não foi possível abrir a sala.',
      detail: 'Confira a conexão com a internet e cole o convite de novo.',
    });
  });
  win.on('closed', () => { win = null; });
  win.loadFile(home);
}

app.whenReady().then(() => {
  const mac = process.platform === 'darwin';
  const menus = [
    {label: 'Palace Direto', submenu: [
      {label: 'Abrir outro convite', accelerator: 'CmdOrCtrl+L', click: anotherInvite},
      {type: 'separator'},
      {label: 'Sair', role: 'quit'},
    ]},
    {label: 'Editar', submenu: [
      {label: 'Desfazer', role: 'undo'}, {label: 'Refazer', role: 'redo'},
      {type: 'separator'}, {label: 'Recortar', role: 'cut'}, {label: 'Copiar', role: 'copy'},
      {label: 'Colar', role: 'paste'}, {label: 'Selecionar tudo', role: 'selectAll'},
    ]},
    {label: 'Exibir', submenu: [
      {label: 'Aumentar', role: 'zoomIn'}, {label: 'Diminuir', role: 'zoomOut'},
      {label: 'Tamanho original', role: 'resetZoom'}, {label: 'Tela cheia', role: 'togglefullscreen'},
    ]},
  ];
  if (mac) menus.push({role: 'windowMenu'});
  Menu.setApplicationMenu(Menu.buildFromTemplate(menus));
  openWindow();
  app.on('activate', () => { if (!win) openWindow(); });
});
app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
