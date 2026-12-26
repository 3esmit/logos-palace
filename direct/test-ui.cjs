const {chromium} = require('playwright');
const assert = require('node:assert/strict');
const {pathToFileURL} = require('node:url');
const {resolve} = require('node:path');
const setup = process.env.PALACE_NODE_RTC ? require('./test-bridge.cjs') : null;
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM || '/usr/bin/chromium'});
 try {
 const errors=[];
 async function open(name){
  const p=await browser.newPage({viewport:{width:1220,height:780}});
  p.on('pageerror',e=>{console.log(e);errors.push(e.message)});
  p.setDefaultTimeout(8000);
  if(setup)await setup(p);
  await p.goto(process.argv[2].startsWith('http') ? process.argv[2] : pathToFileURL(resolve(process.argv[2])).href);
  await p.fill('#nick',name);
  if(process.env.PALACE_TURN_URL){
    await p.click('#advanced summary');
    await p.fill('#turnUrl',process.env.PALACE_TURN_URL);
    await p.fill('#turnUser',process.env.PALACE_TURN_USER);
    await p.fill('#turnPass',process.env.PALACE_TURN_PASS);
    await p.check('#relayOnly');
  }
  return p;
 }
 const host=await open('Luna');
 await host.click('#host');
 await host.waitForSelector('#people button');
 async function join(name) {
  const g=await open(name);
  await host.click('#invite');
  await host.waitForSelector('#output');
  if(process.env.PALACE_TURN_URL) {
    const sdp=Buffer.from((await host.inputValue('#output')).split('-').pop(),'base64').toString();
    assert.ok(sdp.includes(' typ relay ') && !/ typ (host|srflx) /.test(sdp));
    assert.ok(!sdp.includes(process.env.PALACE_TURN_PASS));
  }
  await g.click('#guest');
  await g.fill('#input',await host.inputValue('#output'));
  await g.click('#process');
  await g.waitForSelector('#output');
  await host.fill('#input',await g.inputValue('#output'));
  await host.click('#process');
  await g.waitForSelector('#people button');
  console.log('connected',name);
  return g;
 }
 const a=await join('Ravi'), b=await join('Nina');
 const say=async(p,msg)=>{await p.fill('#text',msg);await p.press('#text','Enter')};
 await say(a,'Olá, pessoal!');
 await b.locator('#log').getByText('Olá, pessoal!',{exact:false}).waitFor();
 await a.locator('#people button').filter({hasText:'Nina'}).click();
 await say(a,'Sussurro especial');
 for(const p of [a,b])await p.locator('#log .private').filter({hasText:'Sussurro especial'}).waitFor();
 assert.ok(!(await host.innerText('#log')).includes('Sussurro especial'));
 await a.click('#target');
 await b.click('#avatar');await b.selectOption('#hat','👑');await b.selectOption('#glasses','👓');await b.click('#wear');
 await host.locator('.face').filter({hasText:'👑👓'}).waitFor();
 await b.mouse.click(615,445);
 await host.click('#avatar');await host.selectOption('#face','🐸');await host.selectOption('#hat','🎩');await host.click('#wear');
 await say(b,'Que tal abrir uma sala?');
 await say(host,'Vou criar o Jardim!');
 await host.waitForTimeout(400);
 if(process.env.CAPTURE)await host.screenshot({path:process.env.CAPTURE});
 await a.click('#rooms'); await a.click('#create');await a.fill('#roomName','Jardim');await a.selectOption('#theme','jardim');await a.click('#save');
 await a.click('#manage');await a.fill('#script','entrada => Olá, {nome}!\nresposta oi => Boa tarde!\nportal casa => Átrio');await a.check('#lock');await a.click('#save');
 const enter=async p=>p.locator('#directory button').filter({hasText:'Jardim'}).click();
 await b.click('#rooms');await enter(b);
 await b.locator('#list .error').filter({hasText:'trancada'}).waitFor();
 await a.click('#manage');await a.uncheck('#lock');await a.click('#save');
 await a.waitForSelector('#settings',{state:'hidden'});
 await enter(b);
 await b.locator('#log').filter({hasText:'Olá, Nina!'}).waitFor();
 await say(b,'oi');await a.locator('#log').filter({hasText:'Boa tarde!'}).waitFor();
 assert.ok(!(await host.innerText('#log')).includes('Boa tarde!'));
 await say(b,'/casa');await b.locator('#title').filter({hasText:'Átrio'}).waitFor();
 await a.click('#manage');a.once('dialog',d=>d.accept());await a.click('#deleteRoom');
 await a.locator('#title').filter({hasText:'Átrio'}).waitFor();
 await host.click('#manage');host.once('dialog',d=>d.accept());await host.getByText('Desconectar Nina').click();
 await b.waitForSelector('#bye');
 assert.deepEqual(errors,[]);
 console.log('PASS public, private, accessories, room lock, welcome, response, portal, delete, kick');
 } finally {await browser.close()}
})().then(()=>process.exit(0),err=>{console.error(err);process.exit(1)});
