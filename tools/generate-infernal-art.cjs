// Separate Infernal Cup art generator. Retains original 32px pose/rink geometry, no changes to regular assets. Node + ImageMagick.
const fs=require("node:fs"),{execFileSync}=require("node:child_process");
const design=JSON.parse(fs.readFileSync("data/infernal_campaign_art.json"));
const teams=design.teams;
fs.mkdirSync("art/infernal",{recursive:true});
const WIDTH=Number(fs.readFileSync("src/scenes/ice.gd","utf8").match(/const WIDTH = (\d+)/)[1]);
const MID=WIDTH/2;
let W,H,buf,dx=0,dy=0,seed=5;
const rand=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
const int=n=>Math.floor(rand()*n),pick=a=>a[int(a.length)];
function sheet(w,h){W=w;H=h;buf=Buffer.alloc(w*h*4);dx=dy=0}
function save(name){execFileSync('magick',['-size',W+'x'+H,'-depth','8','rgba:-','-strip','PNG32:art/infernal/'+name+'.png'],{input:buf})}
function mix(a,b,k){let v=0;for(let n of [16,8,0])v|=Math.round(((a>>n)&255)*(1-k)+((b>>n)&255)*k)<<n;return v}
function p(x,y,c){x=Math.round(x)+dx;y=Math.round(y)+dy;if(x<0||x>=W||y<0||y>=H||((W===WIDTH&&H===480)&&(y<dy||y>=dy+24))||(W===640&&H===1088&&(x<dx||x>=dx+32||y<dy||y>=dy+32)))return;buf.writeUInt32BE(c*256+255,4*(x+y*W))}
function box(x,y,w,h,c){for(let i=0;i<w;i++)for(let j=0;j<h;j++)p(x+i,y+j,c)}
function line(x,y,a,b,c){let n=Math.max(Math.abs(a-x),Math.abs(b-y),1);for(let i=0;i<=n;i++)p(x+(a-x)*i/n,y+(b-y)*i/n,c)}
function oval(x,y,w,h,c,fill=true){for(let i=-w;i<=w;i++){let r=Math.round(h*Math.sqrt(1-i*i/(w*w)));if(fill)box(x+i,y-r,1,r*2+1,c);else {p(x+i,y-r,c);p(x+i,y+r,c)}}if(!fill)for(let j=-h;j<=h;j++){let r=Math.round(w*Math.sqrt(1-j*j/(h*h)));p(x-r,y+j,c);p(x+r,y+j,c)}}
const dark=0x071228,white=0xf7ffff,steel=0x7892ac,ink=0x0d223e;
const rgb=c=>parseInt(c.slice(1),16);
const stands=design.arenas.map(a=>a.palette.map(rgb));
const faces=[0xffc89a,0xdf946b,0x995b45,0xffdfbc,0xb87550];
// 13px-wide faction-specific head masks. Symbols map to the team's skin/helmet,
// metal trim, eyes and tusk colours; transparent space preserves the silhouette.
const heads=[
 [ // Goblin, riveted cap and flared ears
  '....#####....','...#vvvvv#...','..#hhthhh#...','###hfFffh####','#oFFf#ff#Ffo#','.#offeeffo#..','..#fFfffFo#..','..#ffowff#...','...#oofo#....','....####.....'],
 [ // Orc, heavy mouth and tusks
  '...#######...','..#mmvvvmm#..','..#hhtthhh#..','.#offFffFfo#.','#ofeefffefoo#','.#fffFfFffo#.','.#oowffwooo#.','..#wfffffw#..','...#ooooo#...','....#####....'],
 [ // Ogre, dome and heavy brow
  '....#####....','...#FFFFF#...','..#FfffffF#..','..#offffff#..','.#ooeofefoo#.','#offfFfFfffo#','#ofowffwofoo#','.#offffFffo#.','..#ooooooo#..','...#######...'],
 [ // Wolf, ears and muzzle
  '.##.......##.','.#F#.....#F#.','.#ff#####ff#.','..#FfffFff#..','..#ofeefof#..','..#fffFfff##.','...#Ffffff#o#','....#Ffow##.#','.....#ooo#...','......###....'],
 [ // Revenant, a cowl with luminous visor
  '.....###.....','...##vvv##...','..#vhhhhhv#..','.#hhhoohhhh#.','.#h#ee#ee#h#.','.#h#offfo#h#.','..#h#fof#h#..','..#hh###hh#..','...#hphph#...','....#####....'],
 [ // Bonebreak skeleton
  '...#######...','..#FFFFFFF#..','.#FFfffffFF#.','.#f##fff##f#.','.#f#efofe#f#.','..#ffF#Fff#..','...#FfFfF#...','...#w#w#w#...','...#ooooo#...','....#####....'],
 [ // Ice demon, jagged crystals
  '..#....#...#.','.#F#.##F#.#F#','.#FF#FFFF#FF#','..#FFfffFF#..','..#foeeeoF#..','.#fFfffFffF#.','..#FoFfFoF#..','...#ffwff#...','....#ooo#....','.....###.....'],
 [ // Death knight
  '.....#t#.....','..####v####..','..#mmvvvmm#..','.#mhhthhhhm#.','.#m#eeeee#m#.','.#m#mg#mg#m#.','..#mhm#hm#...','..#mgm#mg#...','...#mmmmm#...','....#####....'],
 [ // Imp
  '.#.........#.','.#F#.....#F#.','..#f#####f#..','..#FFfffFF#..','###offfff####','#o#feeef#foo#','..#fffFff#...','...#fwwf#....','...#oooo#....','....####.....'],
 [ // Hell knight flame crown
  '..#t#...#t#..','..#pt###tp#..','...#tvvvtt#..','..#hhththhh#.','.#h#eeeee#h#.','.#hgmhmhgmh#.','..#hmhmhm#...','..#hthhth#...','...#hhmhh#...','....#####....'],
 [ // Void wraith
  '.....###.....','...##vmm##...','..#vmmmhmv#..','.#hm######m#.','.#h#e#e#e#h#.','.#hm##o##mh#.','..#hm#m#mh#..','...#hmpmh#...','....#mhm#....','.....###.....'],
 [ // Stone demon
  '..#########..','..#FfffffF#..','.#Ff#fff#fF#.','.#f##ff##ff#.','#ooffeefFffo#','#ofofff#Fffo#','.#fff#ff#ff#.','.#foofFfooF#.','..#ooooooo#..','...#######...'],
 [ // Bloodwing
  '.##.......##.','.#tF#...#Ft#.','..#f#####f#..','..#FFfffFF#..','.#FfoeeofFf#.','.#ofFfffFfo#.','..#fFfffFf#..','...#wfffw#...','....#ooo#....','.....###.....'],
 [ // Abyssal knight, fin-crown
  '....#p#p#....','..###ttt###..','.#tFhhthhFt#.','#tF#hhhhh#Ft#','.#t#eeeee#t#.','..#h#f#f#h#..','..#tfofoft#..','...#thhht#...','....#hhh#....','.....###.....'],
 [ // Eternal guard
  '.....#t#.....','....#vVv#....','..##ttttt##..','.#vhhhhhhhv#.','.#h#eeeee#h#.','.#hmwowowmh#.','..#httttth#..','..#vhghgvh#..','...#ttttt#...','....#####....'],
 [ // Infernal Kings, winged crown
  '#t#..#t#..#t#','#pt##tpt##tp#','.##ttttttt##.','..#ttvtvtt#..','.#FfhhthhFf#.','.#foeeeeeof#.','..#fFfffFf#..','..#twtftwt#..','...#tmmmt#...','....#####....'],
 [ // Alien
  '...#######...','..#FFFFFFF#..','.#FFfffffFF#.','#FFfffffffFF#','#f##ffff##ff#','#f#eefffee#f#','.#f#efefe#f#.','..#ffoFff#...','...#fofo#....','....###......']
];
// Geometry and rails are independent of faction decoration. Outside-ice areas
// receive realm-specific architecture; nothing obscures the playable markings.
function starField(x,y,w,h,seed0){
 const old=seed;seed=seed0;
 box(x,y,w,h,0x11172f);
 for(let i=0;i<Math.floor(w*h/90);i++){
  let px=x+int(w),py=y+int(h);
  p(px,py,pick([0xadc9f1,0x596dba,0xf5d9ff,0x76c9d4,0x435877]));
  if(i%11===0){p(px+1,py,0x485a94);p(px,py+1,0x485a94)}
 }
 seed=old;
}
function themeBackdrop(a){
 const [base,accent,third]=stands[a]; const low=mix(base,dark,.55);
 for(let side=0;side<2;side++){
  const y=side?248:0;
  box(0,y,WIDTH,side?22:43,low);
  if(a===4){
   starField(0,y,WIDTH,side?22:43,1476+side);
   for(let x=0;x<WIDTH;x+=96){
    box(x,y,3,side?22:43,base);box(x+3,y,1,side?22:43,accent);
    box(x+7,y+2,82,2,0x829db6);box(x+7,y+(side?19:39),82,2,0x58758e);
   }
   if(!side){
    oval(97,11,19,9,0x3e537f);oval(97,11,17,8,0x9a88bf);
    for(let j=-6;j<=6;j+=3)line(83,11+j,111,14+j,0xc3a6d7);
    line(74,17,118,6,0x9df8e3);line(75,18,119,7,0x537fa5);
   }
  } else {
   for(let x=-12;x<WIDTH+12;x+=a===0?18:a===1?40:a===2?34:44){
    let h=side?18:25;
    if(a===0){
     line(x,y+2,x,y+h,0x80583b);line(x+4,y+4,x+4,y+h,0x473624);
     for(let j=0;j<3;j++){let yy=y+3+j*4,w=6+j*2;for(let k=0;k<w;k++)line(x-k,yy+k,x+k,yy+k,mix(base,accent,.2-j*.03))}
     box(x-4,y+h,9,3,0x73604c)
    }else if(a===1){
     for(let j=0;j<h;j++){let w=Math.min(j,7);box(x-w,y+j,2*w+1,1,j%5===0?0x9ed4ec:0x3d638e)}
     line(x,y+1,x+4,y+h-1,0xa4e6f8);line(x-4,y+h-1,x,y+1,0x6789b9);
    }else if(a===2){
     box(x-5,y+1,10,h,0x281c2c);box(x-4,y+3,2,h-3,0x6d3742);
     line(x,y+2,x-2,y+8,0xff9458);line(x-2,y+8,x+2,y+14,0xe34d39);
     box(x-7,y+h,14,2,0xac593e)
    }else{
      box(x-5,y+3,3,h,0xc18b52);box(x+3,y+3,3,h,0x845838);
      line(x-4,y+8,x,y+1,accent);line(x,y+1,x+4,y+8,accent);
      box(x-2,y+11,5,8,0x8d394c);box(x-1,y+12,1,6,third)
    }
   }
  }
  box(0,y+(side?0:40),WIDTH,2,dark);box(0,y+(side?2:39),WIDTH,1,accent);
 }
}
function themedCrowd(a,f){
 const [base,accent,third]=stands[a]; seed=490+a;
 box(0,0,WIDTH,24,mix(base,dark,.6));
 if(a===4){starField(0,0,WIDTH,24,99217);for(let x of [119,372,557]){oval(x,5,19,7,0x51648d);oval(x,5,16,6,0xa393c7);line(x-23,11,x+23,-1,0x94dfd6);line(x-22,12,x+24,0,0x486484)}}
 // Architectural rhythm is visible above the animated stands.
 for(let x=0;x<WIDTH;x+=28){
  if(a===0){box(x,0,5,20,0x523b2a);box(x+1,0,1,20,0xa77c4d);box(x,4,5,2,0x353224)}
  if(a===1){for(let y=0;y<16;y++){let w=1+Math.floor(y/5);box(x-w,y,2*w+1,1,0x4e7eaf);p(x-w,y,0xb5e7fa)}}
  if(a===2){box(x,0,4,19,0x5a2a32);line(x+2,0,x,7,0xe97b3b);box(x-2,0,8,2,0x93624f);p(x,12,0xffb36c)}
  if(a===3){box(x,0,3,20,0x8e654a);p(x,3,accent);line(x,0,x+13,5,accent);line(x+13,5,x+25,0,0x926e57)}
  if(a===4){box(x,0,3,19,0x5b789c);box(x+1,0,1,6,accent);for(let i=4;i<28;i+=7)p(x+i,1,0xa7d0ef)}
 }
 const skinByRealm=[
 [0x759c65,0xa7976b,0x71875f,0xc69b70],
 [0xb0dcf3,0x9ea9c8,0xe9e1c1,0x6c8aaa],
 [0xba6653,0x8d6886,0xca8b65,0x808084],
 [0xb56568,0x9d637c,0x83a6a0,0xb7a080],
 [0xa2cbaa,0x9ad9d4,0xb6a6d5,0x81a991]];
 for(let row=0;row<(a===4?1:2);row++)for(let x=-2+row*3;x<WIDTH;x+=9){
  let y=(a===4?14:8)+row*6+int(2),c=pick([base,accent,third,0x7e7489,0x50657a]),skin=pick(skinByRealm[a]),raise=(int(5)+f)%4===0;
  box(x,y+4,8,6,dark);box(x+1,y+4,6,5,c);box(x+2,y+5,4,1,mix(c,0xffffff,.4));
  box(x+2,y,5,4,dark);box(x+3,y+1,3,2,skin);
  p(x+3,y+1,a===4?dark:0xffdfa4);p(x+5,y+1,a===4?dark:0xffdfa4);
  if(a===0||a===2||a===3){p(x+1,y,skin);p(x+6,y,skin);p(x+1,y-1,skin);p(x+6,y-1,skin)}
  if(a===1){p(x+3,y-1,0xb3e6fc);p(x+5,y-2,0x83acd7)}
  if(a===4){box(x+2,y,5,3,skin);p(x+2,y+1,dark);p(x+6,y+1,dark)}
  if(raise){line(x+7,y+6,x+8,y+1,c);p(x+8,y,skin)}
 }
 box(0,21,WIDTH,3,dark);box(0,21,WIDTH,1,mix(accent,0xc3d5eb,.5));
 for(let x=0;x<WIDTH;x+=24){box(x,17,1,5,0x879fb7);line(x+2,20,x+5,18,0x718ead)}
}
function rink(a){
 seed=350+a;
 const [base,accent,third]=stands[a];
 sheet(WIDTH,270);box(0,0,WIDTH,270,ink);themeBackdrop(a);
 // Perspective along the side stands and glass.
 for(let side=0;side<=1;side++)for(let y=42;y<254;y+=8)for(let j=0;j<3;j++){
  let x=side?WIDTH-3-6*j:2+6*j;
  let c=mix(pick([base,accent,third,0xff5653,white,0x5975be]),ink,.24);
  let z=y+int(3)-1,dir=side?-1:1,hair=pick([dark,base,0x70405a,0x896837,0x263050]);
  const face=design.teams[a===4?16:a*4+int(4)].skin.map(rgb);
  if(Math.abs(y-146)<6||Math.abs(y-74)<5||Math.abs(y-218)<5){
   box(x-3,y-4,6,8,ink);box(x-3,y-2,6,1,steel);box(x-2,y,1,3,0x405774);continue
  }
  box(x-2,z-1,5,5,c);box(x-1,z+2,4,1,mix(c,ink,.5));box(x-1,z+1,4,1,mix(c,white,.33));
  box(x-2,z-4,4,4,hair);box(x+(dir===1?-1:-2),z-3,3,3,pick(face));
  p(x+dir,z-2,ink);line(x-dir*2,z-3,x-dir*2,z-1,hair);
  if(int(3)===1)box(x-2,z-4,5,2,mix(c,white,.2));
  if(int(4)===0){line(x+dir*2,z+2,x+dir*2,z-2,c);p(x+dir*2,z-3,face[1])}
 }
 const [ice,edge]=design.arenas[a].ice.map(rgb);
 const inside=(x,y)=>Math.hypot(Math.max(0,43-x,x-(WIDTH-43)),Math.max(0,84-y,y-209))-26;
 for(let x=0;x<WIDTH;x++)for(let y=42;y<=253;y++){
  let d=inside(x,y);if(d>12)continue;
  let c=ink;
  if(d<=0){
   let g=Math.max(0,1+d/50),light=.045*Math.cos(x*.048+y*.026);
   // Icy floodlight bands reflect diagonally, fading towards centre ice.
   const u=(x+Math.floor(y*.53)+70)%164;
   if(u<17||u>21&&u<27)light-=.13;
   if(u>30&&u<37)light+=.07;
   c=mix(ice,edge,Math.max(0,Math.min(.9,Math.round((g*g*.55+light+rand()*.028)*24)/24)));
   if(d>-3)c=mix(c,mix(base,0x7f9fb9,.65),.25);
   // Subtle realm-specific reflected texture within the playable surface.
   // Values stay near white for dark puck and skater outlines.
   const rim=Math.max(0,1+d/36);
   if(a===0)c=mix(c,0x91bfa1,rim*.12+(x%47===0?.016:0));
   if(a===1)c=mix(c,0x91cdf4,rim*.16+((x+y*2)%77<2?.045:0));
   if(a===2)c=mix(c,0xf0b694,rim*.19+Math.max(0,Math.sin(x*.09))*.025);
   if(a===3)c=mix(c,0xdcbf8b,rim*.16+((x+y)%88<3?.035:0));
   if(a===4)c=mix(c,0x79c9d9,rim*.18+((x%48===0||y%32===0)?.035:0));
   if(y<70)c=mix(c,0x5690b8,(70-y)*.021);
   if(y>=223)c=mix(c,0x7cb1d0,(y-222)*.017);
   if(x<30||x>WIDTH-30)c=mix(c,0x669bc2,.17);
  }else if(d<=2)c=0xf0c266;
  else if(d<=6)c=d<4?white:d<5?mix(accent,white,.65):mix(base,0xb0c1da,.65);
  else if(d<=8)c=d<7?base:accent;
  else if(d<=11)c=d<=10?0x577997:0x9fbacd;
  p(x,y,c);
 }
 // Rink paint and neutral zone marks.
 const red=0xd75d75, blue=0x3d7eaf;
 for(let x of [42,WIDTH-42]){
  box(x,59,1,176,red);
  let s=x===42?1:-1;
  for(let i=0;i<19;i++){
   let h=i<8?17:Math.round(17*Math.sqrt(1-((i-8)/11)**2));
   box(x+s*i,146-h,1,2*h+1,0x94d4ef);p(x+s*i,146-h,red);p(x+s*i,146+h,red)
  }
  box(x+s*19,140,1,13,red);
  for(let y of [128,164])line(x,y,x-s*22,y+(y<146?-10:10),0xe9a1aa)
 }
 for(let x of [MID-101,MID+101]){box(x-1,59,3,176,blue);box(x,59,1,176,0x81bde3)}
 box(MID-2,59,5,176,0xde6982);
 for(let y=59;y<234;y+=6)box(MID-1,y,3,3,0xffd0d6);
 for(let x of [134,WIDTH-134])for(let y of [103,189]){
  oval(x,y,28,26,red,false);
  for(let s of [-1,1])for(let m of [-1,1]){
   line(x+s*6,y+m*3,x+s*11,y+m*3,red);line(x+s*6,y+m*3,x+s*6,y+m*7,red);
   line(x+s*4,y+m*26,x+s*4,y+m*30,red);
  }
  oval(x,y,3,2,red);line(x-2,y,x+2,y,0xd74b64)
 }
 for(let x of [MID-83,MID+83])for(let y of [103,189])oval(x,y,3,2,0xdc6578);
 // Home-club seal, stamped onto the ice under the live players.
 oval(MID,146,37,36,blue,false);
 oval(MID,146,36,35,0x9fcaea,false);
 oval(MID,146,35,34,mix(0xdeeff8,accent,.095));
 oval(MID,146,30,29,0x80afd3,false);
 oval(MID,146,29,28,0xe5f5fb);
 for(let j=0;j<24;j++){
  const angle=Math.PI*2*j/24;
  const x=MID+Math.round(33*Math.cos(angle)), y=146+Math.round(32*Math.sin(angle));
  box(x-1,y-1,3,3,j%3?0xa3cbe3:0x6ea7cc);
 }
 for(const dir of [-1,1]){
  for(let j=0;j<3;j++){
   const d=dir*(44+j*6);
   line(MID+d,141,MID+d+dir*4,146,0x9cc4de);
   line(MID+d+dir*4,146,MID+d,151,0x9cc4de)
  }
  for(const y of [103,189]){
   const x=MID+dir*(MID-134);
   for(let sign of [-1,1]){
    line(x+28*sign,y-4,x+32*sign,y-4,red);
    line(x+28*sign,y+4,x+32*sign,y+4,red);
   }
  }
 }
 // Curved blade cuts on crossovers, whitening at the edge.
 for(let j=0;j<135;j++){
  const cx=34+int(WIDTH-68),cy=58+int(174),radius=15+int(63),a=rand()*Math.PI*2;
  for(let i=0;i<22;i++){
    let u=cx+Math.round(radius*(Math.cos(a+i*.022)-Math.cos(a)));
    let v=cy+Math.round(radius*(Math.sin(a+i*.022)-Math.sin(a)));
    if(inside(u,v)<-4)p(u,v,mix(buf.readUIntBE((v*WIDTH+u)*4,3),j%2?0x86b0cb:white,j%2?.13:.53))
  }
 }
 // Pale realm watermark inside neutral-centre circle, not a new gameplay marking.
 const markRows=[
 ["....p....","...ppp...","..ppppp..","...ppp...","..ppppp..",".ppppppp.","....p....","....p...."],
 [".p.....p.","ppp...ppp",".ppppppp.",".p.p.p.p.",".ppppppp.","..p.p.p..","..ppppp..","...ppp..."],
 ["....p....","...pp....","..ppp.p..","..ppppp..",".ppppppp.",".ppp.ppp.","..pp.pp..","...ppp..."],
 ["p...p...p","pp.ppp.pp","ppppppppp",".ppppppp.",".p.p.p.p.","..ppppp..","..ppppp..","........."],
 ["...ppp...","..ppppp..","..ppppp..",".ppppppp.","ppppppppp",".ppppppp.","..p.p.p..","...p.p..."]
 ][a];
 for(let yy=0;yy<markRows.length;yy++)for(let xx=0;xx<9;xx++)if(markRows[yy][xx]==='p')box(MID-13+xx*3,134+yy*3,3,3,mix(ice,base,.27));
 // Fine skate cuts and light caught by the ice.
 for(let i=0;i<1710;i++){
   let x=18+int(WIDTH-36),y=59+int(176),len=3+int(23),slope=rand()-.5,curve=(rand()-.5)*.02,bright=int(2);
   for(let j=0;j<len;j++){
    let u=x+j,v=Math.round(y+j*slope+j*j*curve);
    if(inside(u,v)<-1&&int(6)>0){let k=(v*WIDTH+u)*4;let old=buf.readUIntBE(k,3);p(u,v,mix(old,bright?white:0x73a2c8,bright?.38:.09))}
   }
 }
 // Recessed goals with a net, painted steel posts and an ice shadow.
 for(let x of [42,WIDTH-42]){
  let s=x===42?-1:1;
  for(let i=0;i<=14;i++){
   let h=16-Math.floor(i/4);
   box(x+s*i,150-h,1,h*2+1,0x86b5d4);
   for(let j=-h;j<=h;j++){
    const depth=i+j*.19;
    const mesh=((i+j)%4===0||(i-j)%4===0);
    p(x+s*i,146+j,mesh?mix(white,0x9ab8d0,i/32):mix(0x98c1dd,0x416588,Math.max(0,depth*.053)));
   }
   p(x+s*i,146-h,0xd51f43);p(x+s*i,146+h,0xb32144);
  }
  for(let j of [-1,1]){
   line(x,146+j*16,x+s*13,146+j*13,0xdf2540);
   box(x-1,145+j*16,3,3,0x9e1534);box(x-1,144+j*16,3,2,0xff4b54)
  }
  box(x+s*15,133,1,27,0x7a1a36);
  box(x+s*8,131,1,31,0x9c3848);box(x+s*9,131,1,30,0xf06666);
  line(x+s*14,133,x+s*8,140,0xf34a50);line(x+s*14,159,x+s*8,152,0xb32d3f);
  box(x+s*14,133,1,27,0xac3650);box(x,129,1,33,0xe52646);box(x-s,130,1,31,0xff8c85)
 }
 for(let side=0;side<2;side++){
  const x=side?WIDTH-1:0,d=side?-1:1;
  for(let y=81;y<222;y+=20) {
   let edge=x+d*9;
   line(edge,y,edge+d*8,y,0x617e9c);
   line(edge,y+1,edge+d*8,y+1,0xf2faff);
   line(edge+d*3,y+4,edge+d*6,y+7,0xaacdde)
  }
  box(x+d*5-3,140,7,11,dark);box(x+d*5-2,141,5,5,0xb22447);box(x+d*5-1,141,3,2,0xff8275);
  box(x+d*5-2,147,5,3,0x96c9ae);
 }
 for(let x of [10,WIDTH-11])for(let y=86;y<227;y+=22)box(x-2,y,5,1,0x6492a9);
 for(let y of [43,238]){
   box(40,y-1,WIDTH-80,13,mix(base,ink,.75));box(40,y-1,WIDTH-80,1,accent);box(40,y+11,WIDTH-80,1,mix(accent,0xb7c5da,.5))
 }
 save('arena'+a)
}
for(let a=0;a<5;a++)rink(a);
sheet(WIDTH,24*20);for(let a=0;a<5;a++)for(let i=0;i<4;i++){dy=(a*4+i)*24;themedCrowd(a,i)}save('fans');
// Sprite coordinates relative to the skater's 32x32 frame. The ice contact point is (16,27).
sheet(32*20,32*2*teams.length);
const navy=0x101a34,black=0x050e20,graphite=0x30405a,silver=0xb7d7e6,ice=0xe9f6ff;
function stroke(x,y,a,b,w,c){let n=Math.max(1,Math.abs(a-x),Math.abs(b-y));for(let i=0;i<=n;i++)oval(Math.round(x+(a-x)*i/n),Math.round(y+(b-y)*i/n),w,w,c)}
function tile(u,v,pal,rows){rows.forEach((s,y)=>[...s].forEach((char,x)=>{if(pal[char]!==undefined)p(x+u,y+v,pal[char])}))}
function skater(t,away,f){
 dx=f*32;dy=(t.id*2+away)*32;
 const transition=f-16;
 if(transition>=0)f=[1,0,2,0][transition];
 let [primary,secondary,tertiary]=t.colors.map(c=>parseInt(c.slice(1),16));
 const lum=c=>.299*(c>>16)+.587*((c>>8)&255)+.114*(c&255);
 if(lum(primary)>160)primary=lum(secondary)<145?secondary:mix(primary,ink,.55);
 if(Math.abs(lum(primary)-lum(secondary))<48)secondary=mix(secondary,white,.5);
 const jersey=away?ice:primary, shade=mix(jersey,ink,away?.25:.39), bright=mix(jersey,white,away?.85:.33), trim=away?primary:secondary, pip=away?secondary:tertiary;
 const helm=away?white:mix(primary,black,.16), pants=mix(primary,navy,.62), sock=away?ice:mix(ice,primary,.16);
 const glove=mix(primary,black,.47), gloveHi=mix(primary,silver,.36);
 const [skin,skinHi,low]=t.skin.map(rgb);
 const down=f>=10&&f<=12,up=f>=13,vertical=down||up,goalie=f>=7&&f<=9;
 const stride=vertical?(f-10)%3:f, crouch=f===5||f===8,charge=f===3,swing=f===4;
 const Y=crouch?4:stride===0?1:0, X=vertical?16:goalie?16:charge?14:crouch?18:transition===0?17:transition===2?15:16;
 const pal={'#':black,'n':navy,'g':graphite,'w':white,'h':helm,'v':mix(helm,white,.34),'i':ice,'s':silver,'b':shade,'J':jersey,'H':bright,'t':trim,'p':pip,'G':glove,'L':gloveHi,'f':skin,'F':skinHi,'e':rgb(t.eye),'o':low,'a':pants,'S':sock,'z':steel,'m':mix(helm,black,.43),'V':mix(helm,white,.74),'R':mix(gloveHi,white,.45),'c':0x81c3da};
 function boot(x,y,left){
   tile(x-(left?5:2),y-3,pal,left?['...####.','..#sgn#.','.######.','##nnnn#.','.swwss..','zzzzzz..']:['.####...','.#ngs#..','.######.','.#nnnn##','..sswws.','..zzzzzz']);
 }
 function leg(hip,knee,foot,back){
   const [x,y]=knee,[u,v]=foot;
   stroke(x,y,u,v-2,2,black);stroke(x,y,u,v-2,1,back?silver:sock);
   box(x-1,y,3,1,trim);line(x-1,y+1,x+1,y+1,primary);
   stroke(hip,17+Y,x,y-1,3,black);stroke(hip,17+Y,x,y-1,2,back?navy:pants);
   line(hip-1,17+Y,x-1,y-1,back?graphite:gloveHi);
   box(x-1,y-1,3,1,secondary);
   p(x-1,y+2,white);p(x+1,y+2,steel);p(hip+1,18+Y,trim);
   boot(u,v,vertical?u<16:back&&stride===1);
 }
 function mitt(x,y){
   tile(x-2,y-2,pal,['.###.','#RLL#','#Gtt#','#LnG#','.###.'])
 }
 function sleeve(x,y,k,l,u,v){
   stroke(x,y,k,l,3,black);stroke(k,l,u,v,2,black);
   stroke(x,y,k,l,2,shade);stroke(k,l,u,v,1,jersey);
   line(x-1,y-1,k-1,l-1,jersey);box(x-1,y-2,3,1,bright);
   line(x-1,y-1,x+1,y-1,trim);p(x-2,y,bright);
   box(k-2,l-1,4,1,trim);box(k-2,l,4,1,pip);mitt(u,v)
 }
 function stick(x,y,u,v,bx,by){
   line(x-1,y,u-1,v,black);line(x+1,y,u+1,v,black);line(x,y,u,v,0xb48150);
   line(x,y,x+Math.round((u-x)*.2),y+Math.round((v-y)*.2),black);
   stroke(u,v,bx,by,1,black);line(u,v,bx,by,graphite);
   for(let j=1;j<=3;j+=2)p(u+(bx-u)*j/4,v+(by-v)*j/4,silver);
   p(bx,by,steel)
 }
 function helmet(x,y){
  const mask=heads[t.id];
  for(let j=0;j<mask.length;j++)for(let k=0;k<13;k++){
   let char=mask[j][k];
   if(up&&['e','w','f','F'].includes(char)&&j>3)char=j>6?'o':'h';
   else if(!vertical&&!goalie&&j>=4&&k<4&&(char==='e'||char==='w'))char='o';
   if(pal[char]!==undefined)p(x-6+k,y+j,pal[char]);
  }
  // Goaltenders retain a visible cage as well as their distinct monster head.
  if(goalie)tile(x-3,y+5,pal,['#######','#sg#gs#','#zczcz#','#s#t#s#','.#####.']);
 }
 if(f===6){
  stroke(7,23,20,23,4,black);stroke(8,22,18,22,3,jersey);
  stroke(18,23,24,19,3,navy);stroke(24,19,28,23,2,black);line(24,19,28,23,sock);boot(26,24,false);
  box(15,20,2,6,trim);helmet(6,17);sleeve(12,22,15,25,19,26);stick(11,28,25,27,29,25);return
 }
 if(goalie){
  for(let sign of [-1,1]){
   const x=16+sign*(f===8?8:5);
   stroke(16,17,x,21,3,navy);
   if(f===8){
    stroke(x,24,x+sign*4,26,3,black);stroke(x,24,x+sign*4,26,2,ice);
    for(let j=0;j<3;j++)box(x+sign*j*2,23+j,1,4,j===1?trim:steel);
   }else{
    boot(x,27,sign<0);tile(x-3,18,pal,['.#####.','#swiiw#','#wttts#','#wspps#','#izzzs#','#wwiis#','#wzzzs#','#stttp#','.#####.']);
   }
  }
 }else{
  const legs=vertical?[[[12,21],[12,27],[20,21],[20,27]],[[11,21],[7,25],[18,21],[17,27]],[[14,21],[15,27],[21,21],[25,25]]]:
   [[[11,21],[9,27],[21,21],[18,27]],[[9,21],[5,25],[19,21],[16,27]],[[14,21],[13,27],[22,20],[23,25]],[[12,20],[8,27],[20,21],[18,27]],[[11,20],[6,25],[21,21],[20,27]],[[10,22],[6,27],[21,23],[20,27]]];
  // In-between poses carry the weight from blade to blade during a stride.
  const push=[
   [[10,21],[7,26],[20,21],[17,27]],[[11,21],[9,25],[18,21],[16,27]],
   [[13,21],[12,27],[21,20],[21,26]],[[12,21],[10,27],[21,21],[20,25]]
  ];
  let [k1,b1,k2,b2]=transition>=0?push[transition]:legs[stride];leg(X-3,k1,b1,true);leg(X+3,k2,b2,false)
 }
 let left=[X-6,14+Y,X-3,16+Y],right=[X+7,12+Y,X+6,16+Y];
 if(transition>=0){
  left[1]+=[-1,0,1,0][transition];left[2]+=[1,0,-1,0][transition];
  right[3]+=[0,-1,0,1][transition];
 }
 if(charge){left=[7,11,7,8];right=[20,12,15,12]}
 if(swing){left=[15,15,21,13];right=[24,10,26,8]}
 if(crouch){left=[10,17,13,19];right=[25,15,26,16]}
 if(vertical){left=[8,13+Y,8,17+Y];right=[24,13+Y,23,17+Y]}
 if(goalie){left=f===9?[8,10,7,6]:[8,13+Y,7,15+Y];right=[23,13+Y,24,16+Y]}

 // Faction armour silhouette behind the torso. Keep all skate and stick geometry.
 if([1,2,6,7,9,11,13,14,15].includes(t.id)){
  for(let sign of [-1,1]){
   const sx=X+sign*6, sy=10+Y;
   oval(sx,sy,3,2,black);oval(sx,sy,2,1,trim);
   p(sx+sign*2,sy-2,trim);p(sx+sign*3,sy-3,pip);
   if(t.id===2||t.id===11){box(sx-2,sy,5,2,shade);box(sx-2,sy-1,5,1,gloveHi)}
  }
 }
 if([8,10,12].includes(t.id)){
  for(let sign of [-1,1]){
   const sx=X+sign*5,sy=10+Y;
   line(sx,sy+6,sx+sign*7,sy-2,black);
   line(sx+sign*2,sy+4,sx+sign*5,sy-1,trim);
   line(sx+sign*4,sy+3,sx+sign*6,sy+1,pip);
  }
 }
 if(!vertical)sleeve(X+4,10+Y,...right);
 tile(X-6,8+Y,pal,['..#########..','.#HHHHJJJHt#.','#HtJJJbbJJtb#','#HJJJJJJJJJb#','#bJJJJJJJJJb#','.bHJJJJJJJbb#','.bJJJJJJJJJb#','.bbJJJJJbJbb#','.btttttttttb#','.bpppppppppb#','.bbbbbbbbbbb#','..##########.']);
 if(!up){
  if(t.pattern==='sash')for(let j=0;j<7;j++)box(X+3-j,10+j+Y,2,1,trim);
  if(t.pattern==='hoops')box(X-4,13+Y,10,2,trim);
  if(t.pattern==='chevron')for(let j=-4;j<=4;j++)p(X+j+1,14+Y-Math.floor(Math.abs(j)/2),trim);
  const emblems=[['.ttt.','tptpt','.ttt.','..p..'],['t...t','.t.t.','..p..','..t..'],['.ttt.','ttptt','.ttt.','..p..'],['t...t','ttppt','.tpt.','..t..'],['..p..','.ptp.','..p..','.p.p.'],['.ttt.','tptpt','.ttt.','t.t.t'],['..t..','.ttt.','ttptt','..t..'],['.ttt.','tptpt','.ttt.','.t.t.'],['t...t','.t.t.','..p..','.ttt.'],['..p..','.ptp.','ptttp','.ppp.'],['..p..','.p.p.','p.t.p','.p.p.'],['.ttt.','ttptt','ttttt','.ttt.'],['t...t','ttptt','.tpt.','..p..'],['..t..','t.t.t','.ttt.','..p..'],['..p..','.ttt.','ppppp','.ttt.'],['t.t.t','ttttt','tptpt','.ttt.'],['.ppp.','p.t.p','.ppp.','..t..']];
  tile(X+(vertical?-2:0),11+Y,pal,emblems[t.id])
 }
 helmet(X+(vertical?0:goalie?1:charge?0:3),Y);
 if(vertical)sleeve(X+5,10+Y,...right);
 if(up){stick(24,19+Y,21,1,25,1);mitt(23,17+Y)}
 else if(down){stick(6,15+Y,22,28,17,29);mitt(8,17+Y)}
 else if(charge)stick(2,5,17,13,18,15);
 else if(swing)stick(10,19,28,5,30,2);
 else if(goalie)stick(22,10+Y,25,27,18,28);
 else stick(X-7,12+Y,25,27,30,27);
 sleeve(X-4,10+Y,...left);
 if(!vertical)mitt(right[2],right[3]);
 if(goalie){
  tile(left[2]-4,left[3]-4,pal,['..####..','.#ssww#.','#wpttsw#','#wzgzsw#','#szgzsw#','.#stts#.','..####..']);
  tile(right[2]-2,right[3]-3,pal,['#####','#sww#','#tts#','#wps#','#wis#','#####'])
 }
}
for(const t of teams)for(let a=0;a<2;a++)for(let f=0;f<20;f++)skater(t,a,f);
save('kits');

// Team crest silhouettes are unique to the faction, using the same 13px icon
// as the skater. All assets remain in art/infernal, outside the local catalogue.
const font=execFileSync('magick',['art/type.png','-depth','8','rgba:-']);
function word(s,x,y,col){
  for(let n=0;n<s.length;n++)for(let yy=0;yy<7;yy++)for(let xx=0;xx<5;xx++){
    if(font[(yy*576+(s.charCodeAt(n)-32)*6+xx)*4+3])p(x+n*6+xx,y+yy,col)
  }
}
sheet(256,96);
for(const t of teams){
 dx=t.id%8*32;dy=Math.floor(t.id/8)*32;
 const [base,trim,accent]=t.colors.map(rgb);
 const [skin,skinHi,low]=t.skin.map(rgb);
 const shape=t.id%5;
 for(let y=1;y<31;y++){
  let radius;
  if(shape===0)radius=y<5?6+y*2:y<16?13:Math.max(1,13-Math.ceil((y-15)**2/18));
  else if(shape===1)radius=Math.floor(14*Math.sqrt(Math.max(0,1-((y-15)/15)**2)));
  else if(shape===2)radius=Math.min(13,5+y,Math.floor((30-y)*.75)+3);
  else if(shape===3)radius=Math.min(13,6+y*2,6+(30-y)*2);
  else radius=Math.min(13,2+y,2+30-y);
  for(let x=15-radius;x<=16+radius;x++){
   let edge=Math.min(x-15+radius,16+radius-x,y-1,30-y);
   p(x,y,edge<=0?dark:edge===1?trim:edge===2?mix(base,trim,.5):mix(base,dark,y/88));
  }
 }
 // Crossed hockey-stick accents under the crest mascot.
 line(7,10,24,22,mix(trim,dark,.38));line(24,10,7,22,mix(trim,dark,.38));
 line(7,21,5,24,trim);line(24,21,26,24,trim);
 const pal={'#':dark,'f':skin,'F':skinHi,'o':low,'e':rgb(t.eye),'h':base,'v':mix(base,white,.5),'V':white,'m':mix(base,dark,.6),'g':mix(base,white,.3),'w':0xffefd0,'t':trim,'p':accent};
 for(let y=0;y<heads[t.id].length;y++)for(let x=0;x<13;x++){
  let c=pal[heads[t.id][y][x]];
  if(c!==undefined){p(x+9,y+6,dark);p(x+9,y+5,c)}
 }
 // A separate shadow improves the monogram at exact 32px size.
 word(t.monogram,10,17,dark);word(t.monogram,10,16,white);
 for(let x=-4;x<=4;x++)p(15+x,26-Math.floor(Math.abs(x)*.4),accent);
}
save('crests');
// Campaign-only boards: 2×11px strips per arena, 100px repeat period.
sheet(700,110);
const boardNames=['SAVAGE WILDS','FROZEN DEAD','ABYSSAL LEAGUE','INFERNAL THRONE','ORBITAL ARENA'];
for(let a=0;a<5;a++)for(let side=0;side<2;side++){
 dy=(a*2+side)*11;
 const [base,trim,accent]=stands[a];
 const label=side===0?boardNames[a]:(a===4?'ALIEN LEAGUE':'INFERNAL CUP');
 box(0,0,700,11,mix(base,dark,.6));box(0,0,700,1,trim);box(0,10,700,1,accent);
 for(let i=0;i<7;i++){
  const x=i*100;
  word(label,x+Math.floor((100-(label.length*6-1))/2),2,side?trim:white);
  box(x+1,4,2,3,accent);box(x+97,4,2,3,accent);
 }
}
save('strips');
