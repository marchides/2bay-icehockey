const {chromium}=require(process.env.PW);
const assert=require('node:assert/strict');
(async()=>{
 let b=await chromium.launch({executablePath:'/usr/bin/microsoft-edge-stable',headless:true,args:['--no-sandbox']});
 let n=0;
 const check=(ok,label)=>{assert(ok,label);n++;console.log('PASS',label)};
 try{
  const host=await (await b.newContext({viewport:{width:1440,height:900}})).newPage();
  const guest=await (await b.newContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true})).newPage();
  for(const p of [host,guest]){
   await p.goto('http://127.0.0.1:39742/');
   await p.evaluate(async()=>{
    window.messages=[];window.socket=new WebSocket('ws://127.0.0.1:39741/ws');
    socket.onmessage=e=>messages.push({body:JSON.parse(e.data),at:Date.now()});
    await new Promise((resolve,reject)=>{socket.onopen=resolve;socket.onerror=reject;});
   });
  }
  await host.evaluate(()=>socket.send(JSON.stringify({type:'create',protocol:2})));
  await host.waitForFunction(()=>messages.some(m=>m.body.type==='created'));
  let code=await host.evaluate(()=>messages.find(m=>m.body.type==='created').body.code);
  await guest.evaluate(code=>socket.send(JSON.stringify({type:'join',protocol:2,code})),code);
  await guest.waitForFunction(()=>messages.some(m=>m.body.type==='joined'));
  await host.waitForFunction(()=>messages.some(m=>m.body.type==='peer'&&m.body.connected));
  check(true,'two real browser WebSockets join same room');
  await host.evaluate(()=>socket.send(JSON.stringify({type:'start',home:53,away:54,coop:true,settings:{period_minutes:1}})));
  await guest.waitForFunction(()=>messages.some(m=>m.body.type==='start'));
  check(true,'browser receives host start');
  // Two simultaneous independent streams for two seconds at gameplay cadence.
  const [hs,gs]=await Promise.all([
    host.evaluate(async()=>{const out=[];for(let seq=0;seq<40;seq++){
      let at=Date.now();out.push(at);socket.send(JSON.stringify({type:'snapshot',seq,state:{players:Array.from({length:12},(_,i)=>({id:i,x:seq+i,y:100})),at}}));await new Promise(r=>setTimeout(r,50));}
      return out;
    }),
    guest.evaluate(async()=>{const out=[];for(let seq=0;seq<60;seq++){
      out.push(Date.now());socket.send(JSON.stringify({type:'input',seq,move:[.25,-.5],down:[4],taps:seq%9===0?[5]:[]}));await new Promise(r=>setTimeout(r,33));}
      return out;
    })
  ]);
  await host.waitForFunction(()=>messages.filter(m=>m.body.type==='input').length===60);
  await guest.waitForFunction(()=>messages.filter(m=>m.body.type==='snapshot').length===40);
  let h=await host.evaluate(()=>messages.filter(m=>m.body.type==='input'));
  let g=await guest.evaluate(()=>messages.filter(m=>m.body.type==='snapshot'));
  check(h.every((m,i)=>m.body.seq===i)&&g.every((m,i)=>m.body.seq===i),'ordered 30Hz input and 20Hz snapshots, zero loss');
  let lat=h.map(m=>m.at-gs[m.body.seq]).concat(g.map(m=>m.at-hs[m.body.seq])).sort((a,b)=>a-b);
  console.log('LOOPBACK_MS median',lat[Math.floor(lat.length/2)],'p95',lat[Math.ceil(lat.length*.95)-1],'max',lat.at(-1),'frames',lat.length);
  await guest.evaluate(()=>socket.close());
  await host.waitForFunction(()=>messages.some(m=>m.body.type==='peer'&&!m.body.connected));
  check(true,'browser close notifies peer');
  await host.close();
  console.log('TOTAL',n);
 }finally{await b.close();}
})().catch(e=>{console.error(e);process.exitCode=1});
