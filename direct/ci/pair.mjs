// Two fresh browsers on different runners. The temporary fragment is passed
// only between jobs. Keep it and network addresses out of the public report.
import {createHash,randomBytes} from 'node:crypto';
import {chromium} from 'playwright';
const secret=process.env.PAIR_TOKEN;
if (!/^[0-9a-f]{64}$/.test(secret)) throw Error('Missing temporary test key');
const id=process.platform!=='linux'?'Luna':'Ravi';
const other=id==='Luna'?'Ravi':'Luna';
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
  for (let i=0;;i++){
    const res=await page.request.post(origin+'/signal',{data:{group,token,op:'done'}});
    if(res.ok())break;
    if(res.status()!==403||i>=80)throw Error('session authorization timeout');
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
  stage='site';
  await page.goto(origin+'/#'+secret);
  await page.locator('#nick').fill(id);
  const opening=page.waitForResponse(res=>res.url()===origin+'/signal' &&
    res.request().postDataJSON()?.op==='open');
  await page.locator('#host').click();
  const {turn}=await (await opening).json();
  if(!turn || turn.community)throw Error('test must force TURN');
  stage='remote participant';
  await page.locator('#people button').filter({hasText:other}).waitFor();
  stage='selected TURN route';
  await page.locator('#via').filter({hasText:'TURN'}).waitFor();
  console.log('Selected route: TURN');
  async function send(message){
    await page.fill('#text',message);
    await page.click('#chat button');
    await see(message,message.startsWith('private-'));
  }
  async function see(text,priv=false){
    await page.locator(priv?'#log .private':'#log .line:not(.private)').filter({hasText:text}).first().waitFor();
  }
  stage='public message';
  await send('hello-'+id);
  await see('hello-'+other);
  console.log('Public round trip verified');
  stage='private message';
  await page.locator('#people button').filter({hasText:other}).click();
  await send('private-'+id);
  await see('private-'+other,true);
  if(await page.locator('#log .line:not(.private)').filter({hasText:'private-'}).count())throw Error('private text in public log');
  console.log('Private round trip verified');
  await page.click('#target');
  stage='avatar update';
  await page.click('#avatar');
  await page.selectOption('#hat','👑');
  await page.click('#wear');
  await page.locator('#look').waitFor({state:'hidden'});
  await page.locator('.actor').filter({hasText:id}).filter({hasText:'👑'}).waitFor();
  await page.locator('.actor').filter({hasText:other}).filter({hasText:'👑'}).waitFor();
  console.log('Both avatar changes verified');
  stage='remote acknowledgement';
  await send('done-'+id);
  await see('done-'+other);
  await page.waitForTimeout(2000);
  console.log('Verified bidirectional public chat, encrypted whisper, and avatar.');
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
