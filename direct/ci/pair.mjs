// Fresh browsers on different runners. The temporary fragment passed
// between jobs is disposable. Never run this with a real invitation.
import {createHash,randomBytes} from 'node:crypto';
import {chromium} from 'playwright';
const secret=process.env.PAIR_TOKEN;
if (!/^[0-9a-f]{64}$/.test(secret)) throw Error('Missing temporary test key');
const id=process.env.PALACE_NICK;
const names=['Luna','Ravi','Sol'];
if(!names.includes(id))throw Error('Missing browser name');
const origin='https://palace-direto.adoredknoll5.chatgpt.site';
const browser=await chromium.launch();
const page=await browser.newPage();
let stage='waiting for the temporary room';
try {
  page.setDefaultTimeout(90000);
  const group=createHash('sha256').update(Buffer.from(secret,'hex')).digest('hex');
  const token=randomBytes(32).toString('hex');
  // A disposable token's idempotent cleanup checks authorization without
  // creating any session. Load the client only after deployment is ready.
  let readySince=0;
  for (let i=0;;i++){
    const res=await page.request.post(origin+'/signal',{data:{group,token,op:'done'}});
    // Different edges can briefly serve the preceding deployment.
    if(res.ok()) {
      readySince ||= Date.now();
      if(Date.now()-readySince>=30000)break;
    } else {
      if(res.status()!==403)throw Error('session authorization failure');
      readySince=0;
    }
    if(i>=80)throw Error('session authorization timeout');
    await page.waitForTimeout(5000);
  }
  page.on('pageerror',e=>console.log('Browser error',e.name));
  page.on('response',async res=>{
    if (res.url()!==origin+'/signal')return;
    const op=res.request().postDataJSON()?.op;
    const data=await res.json().catch(()=>({}));
    if(!res.ok()||op!=='poll'&&op!=='check'||data.list?.length||data.answer)
      console.log('Signal',op,res.status(),op==='open'?(data.host?'host':'guest'):'');
  });
  // Only structured WebRTC state enums. No peer addresses, SDP or invite.
  await page.exposeFunction('rtcState',(event,value)=>console.log(event,value));
  await page.addInitScript(()=>{
    const note=window.rtcState;
    const channel=dc=>{
      for(const e of ['open','close','error'])dc.addEventListener(e,()=>note('channel',e));
    };
    window.RTCPeerConnection=class extends window.RTCPeerConnection{
      constructor(config) {
        super(config);
        this.addEventListener('iceconnectionstatechange',()=>note('ice',this.iceConnectionState));
        this.addEventListener('connectionstatechange',()=>note('rtc',this.connectionState));
        this.addEventListener('icecandidateerror',e=>note('ice error',e.errorCode));
        this.addEventListener('icecandidate',e=>{
          if(e.candidate?.type==='relay')note('relay',e.candidate.relayProtocol);
        });
        this.addEventListener('datachannel',e=>channel(e.channel));
      }
      createDataChannel(...args){
        const dc=super.createDataChannel(...args);
        channel(dc);
        return dc;
      }
    };
  });
  stage='site';
  await page.goto(origin+'/#'+secret);
  await page.locator('#nick').fill(id);
  const opening=page.waitForResponse(res=>res.url()===origin+'/signal' &&
    res.request().postDataJSON()?.op==='open');
  await page.locator('#host').click();
  const {turn,host}=await (await opening).json();
  if(!turn || turn.community)throw Error('test must force TURN');
  stage='remote participants';
  const person=name=>page.locator('#people button').filter({hasText:name});
  for (const name of names)await person(name).waitFor();
  // The room lists the operator first, followed by guests in arrival order.
  const first=await page.locator('#people button').first().textContent();
  const operator=names.find(name=>first.includes(name));
  if(!operator || host!==(operator===id))throw Error('Unexpected operator');
  const guests=names.filter(name=>name!==operator);
  stage='selected TURN route';
  // Every participant must use a TURN candidate. An HTTPS-only network
  // cannot accidentally satisfy the relay test through the emergency path.
  const expected=host?/^2 via TURN$/i:/^via TURN$/i;
  await page.locator('#via').filter({hasText:expected}).waitFor();
  console.log('Selected route: TURN');
  async function send(message){
    await page.fill('#text',message);
    await page.click('#chat button');
    await see(message,message.startsWith('private-'));
  }
  async function see(text,priv=false){
    await page.locator(priv?'#log .private':'#log .line:not(.private)').filter({hasText:text}).first().waitFor();
  }
  async function barrier(prefix){
    await send(prefix+id);
    for(const name of names)await see(prefix+name);
  }
  stage='public message';
  await barrier('hello-');
  console.log('Public round trip verified');
  stage='private message';
  if(!host) {
    const other=guests.find(name=>name!==id);
    await person(other).click();
    await send('private-'+id);
    await see('private-'+other,true);
    await page.click('#target');
  }
  await barrier('received-');
  if(await page.locator('#log .line:not(.private)').filter({hasText:'private-'}).count())throw Error('private text in public log');
  if(host && await page.locator('#log .private').count())throw Error('guest whisper visible to operator');
  console.log(host?'Private exchange hidden from operator':'Private round trip verified');
  stage='avatar update';
  await page.click('#avatar');
  await page.selectOption('#hat','👑');
  await page.selectOption('#glasses','👓');
  await page.click('#wear');
  await page.locator('#look').waitFor({state:'hidden'});
  for (const name of names)
    await page.locator('.actor').filter({hasText:name}).filter({hasText:'👓'}).filter({hasText:'👑'}).waitFor();
  console.log('All three avatar changes verified');
  await barrier('ready-');
  stage='guest-created room';
  await page.click('#rooms');
  if(id===guests[0]) {
    await page.click('#create');
    await page.fill('#roomName','Varanda');
    await page.selectOption('#theme','jardim');
    await page.click('#save');
    await page.locator('#settings').waitFor({state:'hidden'});
    stage='room script';
    await page.click('#manage');
    await page.fill('#roomName','Varanda Azul');
    await page.fill('#script','entrada => Bem-vindo, {nome}!');
    await page.click('#save');
    await page.locator('#settings').waitFor({state:'hidden'});
  } else {
    await page.locator('#directory button').filter({hasText:'Varanda Azul'}).click();
    await page.locator('#list').waitFor({state:'hidden'});
    await page.locator('#log').filter({hasText:'Bem-vindo, '+id+'!'}).waitFor();
  }
  await page.locator('#title').filter({hasText:'Varanda Azul'}).waitFor();
  for(const name of names)await person(name).waitFor();
  console.log('Guest-owned room and script verified');
  stage='remote acknowledgement';
  await barrier('done-');
  stage='guest receipt';
  if(host) {
    for(const name of guests) await see('ack-'+name);
    for(const name of guests) await person(name).waitFor({state:'detached',timeout:30000});
  } else {
    await send('ack-'+id);
  }
  console.log('Verified bidirectional public chat, encrypted whisper, avatars and room.');
} catch {
  console.error('Browser check failed at:',stage);
  const state=await page.evaluate(()=>({
    dialog:document.querySelector('dialog[open]')?.id,
    people:document.querySelectorAll('#people button').length,
    error:document.querySelector('#start .error')?.textContent?.slice(0,140)
  })).catch(()=>null);
  console.log('Browser state',state);
  process.exitCode=1;
} finally {
  await page.goto('about:blank').catch(()=>{});
  await browser.close();
}
