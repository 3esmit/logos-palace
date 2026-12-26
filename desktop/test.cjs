'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {randomBytes} = require('node:crypto');
const {runInNewContext} = require('node:vm');
const {join} = require('node:path');
const {pathToFileURL} = require('node:url');
const {origin, parse} = require('./invite.js');

const fragment = randomBytes(32).toString('hex');
const invite = origin + '/#' + fragment;
const src = name => readFileSync(join(__dirname,name), 'utf8');

test('accept a complete room link even when pasted with surrounding spaces', () => {
  assert.equal(parse(invite),invite);
  assert.equal(parse(' ' + invite + '\n'),invite);
});

test('reject malformed tokens, lookalike hosts, alternate protocols and redirects', () => {
  for (const value of [undefined,null,{},origin,origin+'/',invite.slice(0,-1),invite+'0',
      invite.replace('https:','http:'), invite.replace('/#','/?redirect=elsewhere#'),
      invite.replace('/#','.example.org/#'),invite.replace('/#','@example.org/#'),
      invite.replace('/#','/other#'),invite.replace('#','#%00'),origin+'/#'+'A'.repeat(64),
      'javascript:alert(1)', 'file:///etc/passwd']) assert.equal(parse(value),null);
});

test('a submitted invalid invite remains on the local page, a valid invite opens the room', () => {
  const handlers = {};
  const field = {value:'https://example.org',addEventListener:()=>{},select:()=>{}};
  const error = {};
  const button = {};
  const form = {addEventListener:(type,handler)=>{handlers[type]=handler;}};
  let url;
  const document = {
    getElementById:id=>id==='invite'?field:error,
    querySelector:tag=>tag==='form'?form:button,
  };
  const context = {document,location:{replace:next=>{url=next;}}};
  runInNewContext(src('invite.js')+'\n'+src('home.js'),context);
  handlers.submit({preventDefault(){}});
  assert.ok(error.textContent);
  assert.equal(url,undefined);
  field.value=invite;
  handlers.submit({preventDefault(){}});
  assert.equal(url,invite);
  assert.equal(button.disabled,true);
});

test('desktop sandbox permits only the packaged files, invitation and signal endpoint', () => {
  const hooks = {};
  let prefs,ready;
  const settings = {
    setPermissionCheckHandler:fn=>{hooks.permission=fn;},
    setPermissionRequestHandler:fn=>{hooks.request=fn;},
    webRequest:{onBeforeRequest:fn=>{hooks.url=fn;}},
    on:(event,fn)=>{hooks[event]=fn;},
  };
  const electron = {
    session:{fromPartition:()=>settings},
    app:{isPackaged:true,whenReady:()=>({then:fn=>{ready=fn;}}),on(){}},
    Menu:{setApplicationMenu(){},buildFromTemplate(){}},
    BrowserWindow:class {
      constructor(options) {
        prefs=options.webPreferences;
        this.webContents={
          setWindowOpenHandler:fn=>{hooks.popup=fn;},
          on:(event,fn)=>{hooks[event]=fn;},
        };
      }
      on(){}
      loadFile(path){assert.equal(path,join(__dirname,'home.html'));}
    },
  };
  runInNewContext(src('main.cjs'),{require:name=>name==='electron'?electron:require(name),__dirname,process});
  ready();
  assert.ok(prefs.sandbox && prefs.contextIsolation && prefs.webSecurity);
  assert.ok(!prefs.webviewTag && !prefs.devTools && !prefs.nodeIntegration && !prefs.preload);
  assert.equal(hooks.popup().action,'deny');
  for (const type of ['media','display-capture','clipboard-read','geolocation']) {
    assert.equal(hooks.permission({getURL:()=>invite},type,origin),false);
  }
  const allowed = (url,method='GET',resourceType='mainFrame') => {
    let result;
    hooks.url({url,method,resourceType},({cancel})=>{result=!cancel;});
    return result;
  };
  assert.ok(allowed(pathToFileURL(join(__dirname,'home.html')).href));
  assert.ok(allowed(origin+'/'));
  assert.ok(allowed(origin+'/signal','POST','xhr'));
  for (const url of [origin+'/signal',origin+'/elsewhere','https://example.org/','file:///etc/passwd']) assert.ok(!allowed(url));
  let blocked;
  const event={preventDefault:()=>{blocked=true;}};
  hooks['will-navigate'](event,invite);
  assert.ok(!blocked);
  hooks['will-navigate'](event,'https://example.org');
  assert.ok(blocked);
});
