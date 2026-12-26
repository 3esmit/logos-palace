// Run under Electron. This local smoke test never sends an invitation to the network.
'use strict';
const {app} = require('electron');
const assert = require('node:assert/strict');
const {randomBytes} = require('node:crypto');
const {origin} = require('./invite.js');
const {tmpdir} = require('node:os');
const {join} = require('node:path');
const {mkdtempSync} = require('node:fs');
app.setPath('userData',mkdtempSync(join(tmpdir(),'palace-test-')));
const finish = code => { process.exitCode = code; app.exit(code); };
const fail = error => {
  console.error(error?.message || 'Falha ao verificar o aplicativo');
  finish(1);
};
setTimeout(() => fail(new Error('Electron did not finish in 40s')),40000);
app.once('browser-window-created', (_event, win) => {
  const view = win.webContents;
  view.once('did-fail-load', () => fail(new Error('Could not load the invitation window')));
  view.once('did-finish-load', async () => {
    try {
      const prefs = view.getLastWebPreferences();
      assert.ok(prefs.sandbox && !prefs.nodeIntegration && prefs.contextIsolation);
      const result = await view.executeJavaScript(`(() => {
        const input = document.getElementById('invite');
        input.value = 'https://example.org';
        input.form.requestSubmit();
        return [typeof require, typeof process, document.querySelector('#error').textContent.length > 0];
      })()`);
      assert.deepEqual(result,['undefined','undefined',true]);
      const invite = origin + '/#' + randomBytes(32).toString('hex');
      view.once('will-navigate', (event,url) => {
        const allowed = !event.defaultPrevented && url === invite;
        event.preventDefault();
        if (!allowed) return fail(new Error('Blocked a valid invitation'));
        console.log('PASS: local window, sandbox, rejected foreign URL, allowed Palace invitation');
        finish(0);
      });
      await view.executeJavaScript(`(() => {
        const input = document.getElementById('invite');
        input.value = ${JSON.stringify(invite)};
        input.form.requestSubmit();
      })()`);
    } catch (error) { fail(error); }
  });
});
require('./main.cjs');
