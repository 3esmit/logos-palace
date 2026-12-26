// Test-only adapter. Run the same transport code in a Node process with
// libwebrtc bound to local operator and guests. No browser networking.
const vm = require("node:vm");
const source = require("node:fs").readFileSync(require("node:path").join(__dirname,"transport.js"),"utf-8");
const context=vm.createContext({TextEncoder,TextDecoder,crypto,DOMException,setTimeout,clearTimeout,btoa,atob,RTCPeerConnection:require('@roamhq/wrtc').RTCPeerConnection});
const Transport = vm.runInContext(source+"\nDirectTransport",context);
module.exports=async page=>{
 const links=new Map();
 page.on('close',()=>{for(const t of links.values())t.destroy();links.clear()});
 await page.exposeFunction('__palaceTest',async(i,operation,args)=>{
  if(operation==='new'){
   const send=event=>(...params)=>{page.evaluate(([i,event,params])=>globalThis.__palaceNotify(i,event,params),[i,event,params]).catch(()=>{})};
   links.set(i,new Transport({...args,stun:false,onOpen:send('onOpen'),onClose:send('onClose'),onData:send('onData'),onStatus:send('onStatus')}));
   return;
  }
  if(!links.has(i)||!['invite','accept','finish','send','close','destroy'].includes(operation))throw new Error('invalid test method');
  const result=await links.get(i)[operation](...args);
  if(operation==='destroy')links.delete(i);
  return result;
 });
 await page.addInitScript(()=>{
  const callbacks=new Map();
  globalThis.__palaceNotify=(i,event,params)=>callbacks.get(i)?.[event]?.(...params);
  const Adapter=class{
   constructor(cbs){
    this.id=crypto.getRandomValues(new Uint32Array(3)).join('-');
    callbacks.set(this.id,cbs);
    this.ready=globalThis.__palaceTest(this.id,'new',{turn:cbs.turn,relayOnly:cbs.relayOnly});
   }
   async run(op,args){await this.ready;return globalThis.__palaceTest(this.id,op,args)}
   invite(){return this.run('invite',[])}
   accept(offer){return this.run('accept',[offer])}
   finish(reply){return this.run('finish',[reply])}
   send(id,obj){this.run('send',[id,obj]);return true}
   close(id){this.run('close',[id])}
   destroy(){callbacks.delete(this.id);this.run('destroy',[])}
  };
  Object.defineProperty(globalThis,'DirectTransport',{get:()=>Adapter,set:()=>{},configurable:true});
 });
};
