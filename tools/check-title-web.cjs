const {chromium}=require(process.env.PW),http=require('http'),fs=require('fs'),path=require('path'),assert=require('assert/strict');
const root=path.join(__dirname,'../arcade');
const out=path.resolve(process.env.BAYS_TITLE_CAPTURES||path.join(require('os').tmpdir(),'2bays-title-qa'));fs.mkdirSync(out,{recursive:true});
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
  for(const mode of ['desktop','mobile','reduced']){
   const mobile=mode==='mobile';const ctx=await br.newContext({viewport:mobile?{width:880,height:400}:{width:960,height:540},deviceScaleFactor:mobile?2:1,isMobile:mobile,hasTouch:mobile,reducedMotion:mode==='reduced'?'reduce':'no-preference'});
   const p=await ctx.newPage();const errors=[];
   p.on('pageerror',e=>errors.push(String(e)));p.on('console',m=>{if(/script error|^error:|assertion/i.test(m.text()))errors.push(m.text())});
   await p.goto(url,{waitUntil:'domcontentloaded'});
   await p.waitForFunction(()=>window.hockeyMenuMusicReady==='ready'&&window.hockeyState==='main',null,{timeout:45000});
   assert.equal(await p.title(),"Monty's 2 Bays Ice Hockey League");
   const before=await p.evaluate(()=>({opening:!!document.querySelector('#opening'),wait:window.hockeyTitleWait,state:window.hockeyTitleEntrance,reduced:window.hockeyTitleReducedMotion,media:matchMedia("(prefers-reduced-motion: reduce)").matches}));
   console.log(mode,'before credits finish',before);assert.equal(before.wait,true);assert.equal(before.state,mode==='reduced'?'ready':'waiting');
   if(mobile)await p.locator('#opening').tap();
   await p.waitForSelector('#opening',{state:'detached',timeout:16000});
   if(mode!=='reduced')await p.waitForFunction(()=>window.hockeyTitleEntrance==='revealing');
   if(mode==='desktop'){
    const screenshot1=await p.screenshot({path:path.join(out,'desktop-entrance-1.png'),scale:'css'});
    await p.waitForTimeout(320);
    const screenshot2=await p.screenshot({path:path.join(out,'desktop-entrance-2.png'),scale:'css'});
    assert.notDeepEqual(screenshot1,screenshot2);
   }
   if(mobile){
    // Click the Exhibition row while its visual reveal may still be running; first tap must work.
    const rect=await p.locator('canvas').boundingBox();const scale=Math.min(rect.width/480,rect.height/270);const sx=scale;
    const coord=(x,y)=>[Math.round(rect.x+(rect.width-480*sx)/2+x*sx),Math.round(rect.y+(rect.height-270*sx)/2+y*sx)];
    await p.touchscreen.tap(...coord(90,102));
    await p.waitForFunction(()=>window.hockeyState==='pick',null,{timeout:12000});
    assert.equal(await p.evaluate(()=>window.hockeyTitleEntrance),'ready');
    await p.touchscreen.tap(...coord(40,257));await p.waitForFunction(()=>window.hockeyState==='main');
   }else{
    await p.waitForFunction(()=>window.hockeyTitleEntrance==='ready',null,{timeout:10000});
    await p.keyboard.press('Enter');await p.waitForFunction(()=>window.hockeyState==='pick');
    await p.keyboard.press('Escape');await p.waitForFunction(()=>window.hockeyState==='main');
   }
   assert.equal(await p.evaluate(()=>window.hockeyTitleEntrance),'ready');await p.waitForTimeout(150);
   await p.screenshot({path:path.join(out,mode+'-title-final.png'),scale:'css'});
   assert.deepEqual(errors,[]);console.log('TITLE_OK',mode,'menu music ready, main→pick→main, reveal does not repeat');await ctx.close();
  }
 }finally{await br.close();server.close()}
})().catch(e=>{console.error(e);server.close();process.exitCode=1})
