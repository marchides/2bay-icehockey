const {chromium}=require(process.env.PW),http=require('http'),fs=require('fs'),path=require('path'),assert=require('assert/strict');
const root=path.join(__dirname,'../arcade');
const out=path.resolve(process.env.BAYS_GOD_CAPTURES||path.join(require('os').tmpdir(),'2bays-god-rink-qa'));fs.mkdirSync(out,{recursive:true});
const server=http.createServer((req,res)=>{
 const file=path.join(root,path.basename(req.url.split('?')[0])||'index.html');
 const types={'.wasm':'application/wasm','.pck':'application/octet-stream','.js':'application/javascript','.html':'text/html','.png':'image/png'};
 if(!fs.existsSync(file)){res.writeHead(404);res.end();return}
 res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Content-Length':fs.statSync(file).size});fs.createReadStream(file).pipe(res);
});
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));
 const url='http://127.0.0.1:'+server.address().port+'/';
 const br=await chromium.launch({executablePath:'/usr/bin/microsoft-edge-stable',headless:true,args:['--enable-unsafe-swiftshader','--use-angle=swiftshader']});
 try{
  const p=await br.newPage({viewport:{width:960,height:540},deviceScaleFactor:1,reducedMotion:'reduce'});
  const errors=[];p.on('pageerror',e=>errors.push(String(e)));p.on('console',m=>{if(/script error|^error:|assertion/i.test(m.text()))errors.push(m.text());if(/\[AudioManager\] (match|menu) music/.test(m.text()))console.log(m.text())});
  const state=async s=>p.waitForFunction(s=>window.hockeyState===s,s,{timeout:12000});
  const key=async k=>{await p.keyboard.press(k);await p.waitForTimeout(40)};
  const move=async (dir,n)=>{for(let i=0;i<n;i++)await key(dir)};
  const cap=async n=>{await p.waitForTimeout(120);await p.screenshot({path:path.join(out,n+'.png'),scale:'css'});console.log('SCREEN',n,await p.evaluate(()=>[window.hockeyState,window.hockeyPhase]))};
  const exitMatch=async target=>{
   await key('Escape');await state('menu');await key('ArrowDown');await key('Enter');await state(target);
  };
  await p.goto(url,{waitUntil:'domcontentloaded'});await p.waitForFunction(()=>window.hockeyMenuMusicReady==='ready',null,{timeout:45000});
  await p.waitForSelector('#opening',{state:'detached',timeout:16000});await state('main');await p.waitForFunction(()=>window.hockeyTitleEntrance==='ready');
  await key('g');await state('god');await cap('god-menu-off');
  await move('ArrowDown',6);await key('Enter');await cap('god-menu-on');
  await key('ArrowDown');await key('Enter');await state('god_story');await cap('story-jump-start');
  await move('ArrowUp',3);await cap('story-jump-final');await key('Enter');await state('god_entry');await cap('story-point-menu');
  await key('ArrowDown');await key('Enter');await state('pick');await key('Enter');await state('infernal_hub');await cap('practice-final-hub');
  await key('Enter');await state('play');await p.waitForFunction(()=>window.hockeyPhase==='live',null,{timeout:12000});await cap('practice-final-game');
  await p.keyboard.down('d');await p.waitForTimeout(300);await p.keyboard.up('d');await exitMatch('infernal_hub');await cap('practice-return-hub');
  await key('Escape');await state('main');
  // Normal campaign is still separate. The original fresh browser profile has no normal checkpoint.
  await key('Enter');await state('infernal_start');await key('Enter');await state('infernal_start');await cap('normal-campaign-unwritten');
  await key('Escape');await state('main');
  await key('g');await state('god');await move('ArrowDown',8);await key('Enter');await cap('god-reset');await key('Escape');await state('main');
  // Real exhibition matches use each regional home venue. Selection indices come from the exact club_order.
  let current=28;
  for(const [idx,n] of [[1,'frankston'],[25,'mornington'],[44,'cranbourne'],[38,'sorrento']]){
   await key('Enter');await state('pick');let diff=(idx-current+55)%55;if(diff>27)await move('ArrowUp',55-diff);else await move('ArrowDown',diff);
   await key('Enter');await key('Enter');await state('line');await key('Enter');await state('play');await p.waitForFunction(()=>window.hockeyPhase==='live',null,{timeout:12000});await cap('rink-'+n);
   await p.keyboard.down('d');await p.waitForTimeout(250);await p.keyboard.up('d');
   await exitMatch('main');current=idx;
  }
  assert.deepEqual(errors,[]);console.log('GOD_RINKS_WEB_OK');
 }finally{await br.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
