const {chromium}=require(process.env.PW||'playwright-core'),http=require('http'),fs=require('fs'),path=require('path'),os=require('os');
const output=process.env.BAYS_CAPTURE||fs.mkdtempSync(path.join(os.tmpdir(),'bays-campaign-qa-'));
fs.mkdirSync(output,{recursive:true});
const root=path.join(__dirname,'../arcade');
const server=http.createServer((req,res)=>{
 const file=path.join(root,path.basename(req.url.split('?')[0])||'index.html');
 const types={'.wasm':'application/wasm','.pck':'application/octet-stream','.js':'application/javascript','.html':'text/html','.png':'image/png'};
 if(!fs.existsSync(file)){res.writeHead(404);res.end();return}
 res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Content-Length':fs.statSync(file).size});
 fs.createReadStream(file).pipe(res);
});
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const url='http://127.0.0.1:'+server.address().port+'/';
 const mobile=process.env.MOBILE==='1';
 const profile=path.join(output,'qa-profile-'+(mobile?'mobile':'desktop')+'-'+Date.now());
 let context,p;
 const errors=[];
 const start=async()=>{
  context=await chromium.launchPersistentContext(profile,{executablePath:process.env.BAYS_BROWSER_BIN||'/usr/bin/microsoft-edge-stable',headless:true,viewport:mobile?{width:880,height:400}:{width:1440,height:810},deviceScaleFactor:mobile?2:1,isMobile:mobile,hasTouch:mobile,args:['--enable-unsafe-swiftshader','--use-angle=swiftshader']});
  p=context.pages()[0]||await context.newPage();
  p.on('pageerror',e=>errors.push(String(e)));
  p.on('console',m=>{if(/script error|^error:|invalid|assertion/i.test(m.text())){errors.push(m.text().slice(0,200));console.log('ERR',m.text().slice(0,200))}});
  await p.goto(url,{waitUntil:'domcontentloaded'});
  await p.waitForFunction(()=>window.hockeyMenuMusicReady==='ready',null,{timeout:45000});
  await p.waitForSelector('#opening',{state:'detached',timeout:16000});
  await state('main');
 };
 const sleep=ms=>p.waitForTimeout(ms);
 const state=async name=>p.waitForFunction(s=>window.hockeyState===s,name,{timeout:12000});
 const current=()=>p.evaluate(()=>window.hockeyState);
 const cap=async name=>{await sleep(200);await p.screenshot({path:path.join(output,(mobile?'mobile-':'desktop-')+name+'.png'),scale:'css'});console.log(name,await p.evaluate(()=>[window.hockeyState,window.hockeyPhase,innerWidth,innerHeight]))};
 const key=async k=>{await p.keyboard.press(k);await sleep(100)};
 // Menus use a 480x270 logical coordinate system.
 const tap=async(x,y)=>{const rect=await p.locator('canvas').boundingBox();const scale=Math.min(rect.width/480,rect.height/270);await p.touchscreen.tap(Math.round(rect.x+(rect.width-480*scale)/2+x*scale),Math.round(rect.y+(rect.height-270*scale)/2+y*scale));await sleep(150)};
 const selectMain=async index=>{if(mobile)await tap(90,102+18*index);else{await p.mouse.click(90*3,(102+18*index)*3);await sleep(180)}};
 const advance=async()=>{
  let n=0;
  while(await current()==='infernal_story'&&n++<100){
   if(mobile)await tap(425,257);else await key('Enter');
   if(n===2)await cap('story-dialogue');
  }
  if(n>=100)throw Error('story did not finish');
  await state('infernal_hub');
  console.log('story pages',n)
 };
 const beginCampaign=async()=>{
  await selectMain(6);await state('infernal_start');await cap('campaign-menu');
  if(mobile)await tap(240,139);else{await key('ArrowDown');await key('Enter')}
  await state('pick');
  if(mobile){await tap(88,49)}
  else{await key('ArrowLeft');for(let i=0;i<7;i++)await key('ArrowDown');await key('Enter')}
  await state('infernal_story');await cap('story-opening');await advance();
  await cap('campaign-hub');
 };
 const play=async()=>{
  if(mobile)await tap(240,175);else await key('Enter');
  await state('play');await p.waitForFunction(()=>window.hockeyPhase==='live',null,{timeout:15000});
  await cap('campaign-live');
  if(mobile){
   const cd=await p.context().newCDPSession(p);
   const finger=async(type,pts)=>cd.send('Input.dispatchTouchEvent',{type,touchPoints:pts.map(([x,y],id)=>({x,y,id}))});
   await finger('touchStart',[[113,320]]);await finger('touchMove',[[134,305]]);await finger('touchStart',[[134,305],[833,352]]);
   await sleep(300);await cap('campaign-touch');await finger('touchEnd',[]);
  }else{
   await p.keyboard.down('d');await sleep(450);await p.keyboard.up('d');await key('e');await key('g');await key('g');
  }
 };
 const exitMatch=async()=>{
  // pause and exit through normal controls; if a brief replay intervenes, wait.
  for(let i=0;i<12;i++){
   if(await current()==='menu')break;
   if(mobile)await p.touchscreen.tap(840,53);else await key('Escape');
   await sleep(200);
  }
  await state('menu');
  await cap('campaign-pause');
  if(mobile)await p.touchscreen.tap(520,241);else{await key('ArrowDown');await key('Enter')}
  await state('infernal_hub');
 };
 const listSaves=async()=>{
  // Disposable browser profile, read only: confirm separate persisted files.
  return p.evaluate(async()=>{
   const out={};
   for(const d of await indexedDB.databases()){
    const db=await new Promise((ok,no)=>{const r=indexedDB.open(d.name);r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error)});
    for(const store of db.objectStoreNames){
     const tx=db.transaction(store,'readonly'),os=tx.objectStore(store);
     const rows=await new Promise((ok,no)=>{const r=os.openCursor(),a=[];r.onsuccess=()=>{const c=r.result;if(c){a.push([c.key,c.value]);c.continue()}else ok(a)};r.onerror=()=>no(r.error)});
     for(const [key,v] of rows){
      if(!String(key).includes('bays_')||!String(key).endsWith('.json'))continue;
      try{out[String(key)]=JSON.parse(new TextDecoder().decode(v.contents instanceof Uint8Array?v.contents:new Uint8Array(v.contents)))}catch(e){out[String(key)]=String(e)}
     }
    }
    db.close();
   }
   return out
  });
 };
 const findCampaign=saves=>Object.entries(saves).find(([k])=>k.endsWith('/bays_infernal_v1.json'))?.[1];
 const findLocal=saves=>Object.entries(saves).find(([k])=>k.endsWith('/bays_arcade_v2.json'))?.[1];
 try{
  await start();await cap('title');
  // Use real UI first to write a regular settings/season/custom player fixture.
  if(!mobile){
   await selectMain(4);await state('options');await key('ArrowDown');await key('ArrowLeft');await key('Escape');await state('main');
   await selectMain(3);await state('custom');await key('Enter');await state('edit');await p.keyboard.type('Test Rider');await key('ArrowUp');await key('Enter');await state('custom');await key('Escape');await state('main');
   await selectMain(1);await state('season');await key('ArrowDown');await key('Enter');await state('pick');await key('Enter');await key('r');await state('table');await cap('regular-season-fixture');await key('Escape');await state('main');
  }
  await sleep(1500);
  const before=await listSaves();console.log('before save keys',Object.keys(before),'local fixture',!!findLocal(before));
  await beginCampaign();await play();await exitMatch();
  await sleep(1800);
  const after=await listSaves();console.log('after save keys',Object.keys(after),'campaign',findCampaign(after));
  if(!findCampaign(after)||findCampaign(after).stage!=='in_match'||findCampaign(after).next_match!==0)throw Error('campaign checkpoint not persisted');
  if(!mobile&&(!findLocal(before)||!findLocal(after)||JSON.stringify(findLocal(before))!==JSON.stringify(findLocal(after))))throw Error('campaign modified regular save');
  await context.close();await start();await selectMain(6);await state('infernal_start');
  if(mobile)await tap(240,110);else await key('Enter');
  await state('infernal_hub');await cap('campaign-resume');
  const resumed=await listSaves();if(JSON.stringify(findCampaign(resumed))!==JSON.stringify(findCampaign(after)))throw Error('resume checkpoint mismatch');
  await play();await exitMatch();
  if(mobile){await tap(240,224)}else{await key('Escape')}
  await state('main');
  if(!mobile){
   await selectMain(3);await state('custom');await cap('regular-custom-after');await key('Escape');
  }
  if(errors.length)throw Error(errors.join('; '));
  console.log('EDGE_CAMPAIGN_OK',mobile?'mobile':'desktop');
 }finally{if(context)await context.close();server.close()}
})().catch(e=>{console.error(e);process.exit(1)});
