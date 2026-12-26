// Run in two separate runner pools. Never send a group URL, render an SDP or log IPs.
import assert from 'node:assert/strict';
import { chromium } from 'playwright';

const source='https://raw.githubusercontent.com/evan-brass/swbrd/c637fbeb81abcd910303a3e58e568363121356d4/README.md';
const response=await fetch(source,{signal:AbortSignal.timeout(15000)});
assert(response.ok,'Provider configuration unavailable');
const {iceServers}=JSON.parse((await response.text()).split('```json')[1].split('```')[0]);
const [service]=iceServers;
const urls=['turn:turn.evan-brass.net','turn:turn.evan-brass.net?transport=tcp','turns:turn.evan-brass.net:443?transport=tcp'];
assert.deepEqual(service.urls, urls);
const browser=await chromium.launch({executablePath:process.env.CHROMIUM || undefined});
try {
  const page=await browser.newPage();
  const result=await page.goto('https://palace-direto.adoredknoll5.chatgpt.site/',{timeout:20000});
  assert(result.ok(),'Palace site unavailable');
  assert(await page.locator('#start').isVisible(),'No welcome dialog');
  console.log('Palace UI available');
  const routes=await page.evaluate(service=>new Promise(resolve=>{
    const pc=new RTCPeerConnection({iceServers:[service],iceTransportPolicy:'relay'});
    const protocols=new Set();
    const failures=new Set();
    function done(){
      clearTimeout(timeout);
      pc.close();
      resolve({relayed:[...protocols],failures:[...failures]});
    }
    const timeout=setTimeout(done,16000);
    pc.onicecandidateerror=e=>failures.add(e.errorCode);
    pc.onicecandidate=e=>{
      if(!e.candidate)return done();
      if(e.candidate.type==='relay')protocols.add(e.candidate.relayProtocol||'unknown');
    };
    pc.createDataChannel('palace-availability');
    pc.createOffer().then(offer=>pc.setLocalDescription(offer)).catch(done);
  }),service);
  console.log('TURN availability',JSON.stringify(routes));
  assert(routes.relayed.length,'No TURN allocation on this network');
} finally {
  await browser.close();
}
