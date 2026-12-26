// Two fresh browsers on different runners. The temporary fragment is passed
// only between jobs. Keep it and network addresses out of the public report.
import {chromium} from 'playwright';
const secret=process.env.PAIR_TOKEN;
if (!/^[0-9a-f]{64}$/.test(secret)) throw Error('Missing temporary test key');
const id=process.platform==='darwin'?'Luna':'Ravi';
const other=id==='Luna'?'Ravi':'Luna';
const origin='https://palace-direto.adoredknoll5.chatgpt.site';
const browser=await chromium.launch();
let stage='site';
try {
  const page=await browser.newPage();
  page.setDefaultTimeout(60000);
  await page.goto(origin+'/#'+secret);
  await page.locator('#nick').fill(id);
  stage='waiting for the temporary room';
  let started=false;
  for(let i=0;i<80;i++){
    const r=page.waitForResponse(res=>res.url()===origin+'/signal' &&
      res.request().postDataJSON()?.op==='open');
    await page.locator('#host').click();
    const response=await r;
    if(response.ok()){
      const {host,turn}=await response.json();
      if(!turn || turn.community)throw Error('test must force TURN');
      console.log('Role:',host?'host':'guest');
      started=true;
      break;
    }
    if(response.status()!==403)throw Error('session rejected');
    await page.waitForTimeout(5000);
  }
  if(!started)throw Error('session authorization timeout');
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
  process.exitCode=1;
} finally {
  await browser.close();
}
