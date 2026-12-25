// Original scrolling ice hockey art, 480 x 270 broadcast window. Node + ImageMagick.
const fs=require("node:fs"),{execFileSync}=require("node:child_process");
const teams=JSON.parse(fs.readFileSync("data/teams.json"));
const WIDTH=Number(fs.readFileSync("src/scenes/ice.gd","utf8").match(/const WIDTH = (\d+)/)[1]);
const MID=WIDTH/2;
let W,H,buf,dx=0,dy=0,seed=5;
const rand=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
const int=n=>Math.floor(rand()*n),pick=a=>a[int(a.length)];
function sheet(w,h){W=w;H=h;buf=Buffer.alloc(w*h*4);dx=dy=0}
function save(name){execFileSync('magick',['-size',W+'x'+H,'-depth','8','rgba:-','-strip','PNG32:art/'+name+'.png'],{input:buf})}
function mix(a,b,k){let v=0;for(let n of [16,8,0])v|=Math.round(((a>>n)&255)*(1-k)+((b>>n)&255)*k)<<n;return v}
function p(x,y,c){x=Math.round(x)+dx;y=Math.round(y)+dy;if(x<0||x>=W||y<0||y>=H||(W===WIDTH&&H===384&&(y<dy||y>=dy+24)))return;buf.writeUInt32BE(c*256+255,4*(x+y*W))}
function box(x,y,w,h,c){for(let i=0;i<w;i++)for(let j=0;j<h;j++)p(x+i,y+j,c)}
function line(x,y,a,b,c){let n=Math.max(Math.abs(a-x),Math.abs(b-y),1);for(let i=0;i<=n;i++)p(x+(a-x)*i/n,y+(b-y)*i/n,c)}
function oval(x,y,w,h,c,fill=true){for(let i=-w;i<=w;i++){let r=Math.round(h*Math.sqrt(1-i*i/(w*w)));if(fill)box(x+i,y-r,1,r*2+1,c);else {p(x+i,y-r,c);p(x+i,y+r,c)}}if(!fill)for(let j=-h;j<=h;j++){let r=Math.round(w*Math.sqrt(1-j*j/(h*h)));p(x-r,y+j,c);p(x+r,y+j,c)}}
const dark=0x071228,white=0xf7ffff,steel=0x7892ac,ink=0x0d223e;
const stands=[[0x104679,0x26d6ee,0xeda22f],[0x65334d,0xeab472,0xe77973],[0x174d38,0x43d6ae,0xffc659],[0x415d77,0xf5a276,0xeee2aa]];
const rinkNames=["FRANKSTON RINK","MORNINGTON RINK","CRANBOURNE RINK","SORRENTO RINK"];
// Retro 3x5 signage lettering, native pixels; high contrast against the fascias.
const signage={A:[2,5,7,5,5],B:[6,5,6,5,6],C:[3,4,4,4,3],E:[7,4,6,4,7],F:[7,4,6,4,4],G:[3,4,5,5,3],I:[7,2,2,2,7],K:[5,5,6,5,5],M:[5,7,7,5,5],N:[5,7,7,7,5],O:[2,5,5,5,2],R:[6,5,6,5,5],S:[3,4,2,1,6],T:[7,2,2,2,2],U:[5,5,5,5,7],V:[5,5,5,5,2],W:[5,5,7,7,5],Y:[5,5,2,2,2]," ":[0,0,0,0,0]};
function signText(text,cx,y,color,scale=1){let x=cx-Math.floor((text.length*4-1)*scale/2);for(const ch of text){const g=signage[ch];if(!g)throw Error("Missing sign letter "+ch);g.forEach((bits,j)=>{for(let i=0;i<3;i++)if(bits&(4>>i))box(x+i*scale,y+j*scale,scale,scale,color)});x+=4*scale}}
function landmark(a,x,y,c1,c2){
 // Distinct local motifs on the concourse: pier, vineyard hills, equestrian rails, coastal arches.
 if(a===0){line(x-9,y+4,x+10,y+4,c1);line(x-8,y+1,x+10,y+1,c1);for(let k=-8;k<=8;k+=4)line(x+k,y+1,x+k,y+7,c2);for(let k=-9;k<9;k+=6)line(x+k,y+8,x+k+3,y+8,c1);}
 else if(a===1){for(let k=0;k<4;k++){line(x-10,y+7-k*2,x-1,y+2-k*.4,c1);line(x,y+2-k*.4,x+10,y+7-k*2,c2);}box(x-2,y+1,4,3,c2)}
 else if(a===2){for(let k=-10;k<=10;k+=5)box(x+k,y+1,2,8,c1);for(let k=0;k<2;k++)box(x-10,y+3+k*4,21,1,c2)}
 else {for(let k=-8;k<=8;k+=8){line(x+k-3,y+8,x+k-3,y+3,c1);line(x+k-3,y+3,x+k,y,c2);line(x+k,y,x+k+3,y+3,c2);line(x+k+3,y+3,x+k+3,y+8,c1)}}
}
function venueSign(a,x,y){const [base,accent,third]=stands[a];box(x-43,y,87,8,dark);box(x-42,y+1,85,6,base);box(x-43,y,87,1,accent);box(x-43,y+7,87,1,third);signText(rinkNames[a],x,y+1,white)}

const faces=[0xffc89a,0xdf946b,0x995b45,0xffdfbc,0xb87550];
function crowd(a,f){
 seed=7216+a;const [base,accent,third]=stands[a];
 box(0,0,WIDTH,24,dark);
 // Dark upholstered seating, horizontal terraces and illuminated stair edges.
 for(let y of [0,6,13,20]){
  box(0,y,WIDTH,1,mix(base,steel,.38));
  box(0,y+1,WIDTH,1,mix(base,ink,.55));
 }
 for(let x=0;x<WIDTH;x+=8)for(let y of [5,12,19])box(x,y,6,1,mix(base,dark,.2));
 for(let row=0;row<3;row++){
  const height=[1,7,14][row],tint=[.55,.32,.1][row];
  for(let x=-2+(row%2)*4;x<WIDTH;x+=8){
   let y=height+int(3), skin=mix(pick(faces),ink,tint),hair=pick([dark,0x683832,0x492c2b,0xe0994d,0x152748]),shirt=mix(pick([accent,third,base,base,0xe14a4f,0x479bdd,white,0x273457,0x9d579d,0x428e8a]),dark,tint),cap=int(3),fan=int(6),t=(int(4)+f)%4;
   if(fan===2&&t===1)y--;
   const trim=mix(shirt,white,.5);
   box(x,y+5,8,7,dark);box(x+1,y+4,6,6,shirt);box(x+2,y+4,4,1,trim);
   // Shoulder seams, scarves and a small two-tone highlight instead of flat squares.
   box(x+2,y+5,3,1,mix(shirt,white,.22));p(x+5,y+7,mix(shirt,ink,.3));
   box(x+1,y+6,1,4,mix(shirt,dark,.48));box(x+4,y+6,2,1,trim);
   box(x+1,y,5,4,hair);box(x+2,y-1,3,1,hair);box(x+2,y+1,4,2,skin);box(x+3,y+3,2,1,skin);p(x+2,y+1,hair);p(x+5,y+2,mix(skin,dark,.32));
   p(x+3,y+1,mix(skin,white,.24));p(x+4,y+2,mix(skin,dark,.29));
   if(fan===1){box(x+1,y+4,6,1,third);p(x+2,y+5,white)}
   if(fan===4){p(x+1,y+3,skin);p(x+6,y+4,skin)}
   if(!cap){box(x+1,y,5,1,shirt);box(x+2,y-1,3,1,shirt);box(x+1,y+1,5,1,trim)}
   if(fan===0||fan===3){let z=y+((t==0||t==1)?0:3);line(x+6,y+6,x+7,z,shirt);box(x+7,z,1,2,skin);if(!fan){box(x,z,1,6,shirt);p(x,z,skin);box(x,z-2,8,2,accent);box(x+2,z-2,2,2,white);box(x+6,z-2,2,2,white)}}
  }
 }
 for(let x of [[72,222,447,598],[114,248,424,558],[82,231,441,590],[97,244,424,574]][a]){
  for(let y=0;y<24;y++){let n=4+(y>>3);box(x-n,y,n*2,1,y%4===1?0x56708e:0x19294a);if(y%8===3){p(x-n+1,y,0xffc564);p(x+n-2,y,0xffc564)}}
  line(x-7,0,x-10,22,0x83a8bd);line(x+5,0,x+8,22,0x83a8bd);
 }
 // Camera-side glass, stepped vomitories, bench roofs and the scorekeepers' booth.
 for(const side of [-1,1]){
  const x=MID+side*112-45;
  box(x-2,6,94,17,dark);box(x-1,5,92,2,accent);box(x,7,90,2,base);
  box(x,10,90,10,0x132742);
  for(let j=0;j<9;j++){
   const bx=x+5+j*10,by=11+((f+j)%4===1?1:0),kit=side===1?white:accent;
   line(bx+3,18,bx+6,6,0x07142a);p(bx+6,5,0xe8c589);
   box(bx-4,by+4,8,5,kit);box(bx-2,by+5,4,3,base);p(bx,by+6,white);
   box(bx-3,by,6,5,dark);box(bx-2,by-1,4,1,kit);
   box(bx-2,by,4,2,kit);box(bx-2,by+2,4,2,faces[(j+a)%5]);
   box(bx-3,by+1,6,1,mix(kit,dark,.32));
  }
  box(x,19,90,2,base);box(x,19,90,1,accent);
  for(let j=0;j<9;j++){box(x+10*j,9,1,10,mix(steel,base,.35));p(x+10*j+1,9,white)}
 }
 box(MID-23,3,46,19,0x061226);
 box(MID-23,3,46,2,steel);box(MID-23,5,46,1,accent);
 for(let i=-1;i<=1;i++){
  let x=MID+13*i;
  box(x-4,12,9,9,0x52647f);box(x-3,8,6,5,dark);
  box(x-2,9,4,4,faces[1+i]);box(x-4,14,9,5,0x09182c);
  box(x-3,15,7,3,0x40708f);box(x-2,16,3,1,0x85f3e9);
 }
 for(let x=12;x<WIDTH;x+=39){
  if(x>MID-165&&x<MID+165)continue;
  const y=9+((x+a)%4);
  box(x,y,12,6,dark);box(x+1,y+1,10,4,third);
  box(x+2,y+2,2,2,base);box(x+5,y+2,2,2,base);box(x+8,y+2,2,2,base);
 }
 // Venue fascias are visible in centre ice and at either scrolling end.
 for(const x of [144,MID,WIDTH-144])venueSign(a,x,0);
 for(const x of [35,WIDTH-36]){box(x-12,1,25,10,dark);box(x-11,2,23,8,base);landmark(a,x,1,accent,third)}
 box(0,22,WIDTH,2,dark);box(0,21,WIDTH,1,0x738da7);
 for(let x=0;x<WIDTH;x+=24){box(x,16,1,7,0x829eb7);line(x+3,20,x+5,18,0x86a2bd)}
}
function rink(a){
 seed=350+a;
 const [base,accent,third]=stands[a];
 sheet(WIDTH,270);box(0,0,WIDTH,270,ink);
 // Perspective along the side stands and glass.
 for(let side=0;side<=1;side++)for(let y=42;y<254;y+=8)for(let j=0;j<3;j++){
  let x=side?WIDTH-3-6*j:2+6*j;
  let c=mix(pick([base,accent,third,0xff5653,white,0x5975be]),ink,.24);
  let z=y+int(3)-1,dir=side?-1:1,hair=pick([dark,0x462d2d,0x904728,0xbf8034,0x263050]);
  if(Math.abs(y-146)<6||Math.abs(y-74)<5||Math.abs(y-218)<5){
   box(x-3,y-4,6,8,ink);box(x-3,y-2,6,1,steel);box(x-2,y,1,3,0x405774);continue
  }
  box(x-2,z-1,5,5,c);box(x-1,z+2,4,1,mix(c,ink,.5));box(x-1,z+1,4,1,mix(c,white,.33));
  box(x-2,z-4,4,4,hair);box(x+(dir===1?-1:-2),z-3,3,3,pick(faces));
  p(x+dir,z-2,ink);line(x-dir*2,z-3,x-dir*2,z-1,hair);
  if(int(3)===1)box(x-2,z-4,5,2,mix(c,white,.2));
  if(int(4)===0){line(x+dir*2,z+2,x+dir*2,z-2,c);p(x+dir*2,z-3,0xffce9e)}
 }
 const ice=[0xeefaff,0xfaf3ed,0xeafafd,0xebf4fb][a],edge=[0xaecde3,0xe0cbd0,0xacd8d0,0xb9c2e5][a];
 const inside=(x,y)=>Math.hypot(Math.max(0,43-x,x-(WIDTH-43)),Math.max(0,84-y,y-209))-26;
 for(let x=0;x<WIDTH;x++)for(let y=42;y<=253;y++){
  let d=inside(x,y);if(d>12)continue;
  let c=ink;
  if(d<=0){
   let g=Math.max(0,1+d/42),light=.026*Math.cos(x*.048+y*.026);
   // Icy floodlight bands reflect diagonally, fading towards centre ice.
   const u=(x+Math.floor(y*.53)+70)%164;
   if(u<17||u>21&&u<27)light-=.045;
   if(u>30&&u<37)light+=.035;
   c=mix(ice,edge,Math.max(0,Math.min(.9,Math.round((g*g*.55+light+rand()*.028)*24)/24)));
   if(d>-3)c=mix(c,0x6e9dc5,.23);
   if(y<72)c=mix(c,0x5690b8,(72-y)*.015);
   if(y>=223)c=mix(c,0x7cb1d0,(y-222)*.017);
   if(x<30||x>WIDTH-30)c=mix(c,0x669bc2,.17);
  }else if(d<=2)c=d<=1?0xe7b035:0xffdd63;
  else if(d<=6)c=d<4?0xffffff:d<5?0xf0f3f8:0xb7c8d4;
  else if(d<=8)c=d<7?mix(base,white,.26):base;
  else if(d<=11)c=d<=10?0x577997:0x9fbacd;
  p(x,y,c);
 }
 // Rink paint and neutral zone marks.
 const red=0xd95469, blue=0x4883b5;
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
 oval(MID,146,36,35,0x80b3d7,false);
 oval(MID,146,35,34,mix(ice,accent,.055));
 oval(MID,146,30,29,0x99c2df,false);
 oval(MID,146,29,28,mix(ice,edge,.12));
 for(let j=0;j<24;j++){
  const angle=Math.PI*2*j/24;
  const x=MID+Math.round(33*Math.cos(angle)), y=146+Math.round(32*Math.sin(angle));
  box(x-1,y-1,3,3,j%3?0xc3dced:0x85add0);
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
 for(let j=0;j<98;j++){
  const cx=34+int(WIDTH-68),cy=58+int(174),radius=15+int(63),a=rand()*Math.PI*2;
  for(let i=0;i<22;i++){
    let u=cx+Math.round(radius*(Math.cos(a+i*.022)-Math.cos(a)));
    let v=cy+Math.round(radius*(Math.sin(a+i*.022)-Math.sin(a)));
    if(inside(u,v)<-4)p(u,v,mix(buf.readUIntBE((v*WIDTH+u)*4,3),j%2?0x86b0cb:white,j%2?.09:.28))
  }
 }
 // Fine skate cuts and light caught by the ice.
 for(let i=0;i<1100;i++){
   let x=18+int(WIDTH-36),y=59+int(176),len=3+int(23),slope=rand()-.5,curve=(rand()-.5)*.02,bright=int(2);
   for(let j=0;j<len;j++){
    let u=x+j,v=Math.round(y+j*slope+j*j*curve);
    if(inside(u,v)<-1&&int(6)>0){let k=(v*WIDTH+u)*4;let old=buf.readUIntBE(k,3);p(u,v,mix(old,bright?white:0x73a2c8,bright?.24:.06))}
   }
 }
 // Venue-specific centre-ice wordmark and subtle decorative concourse motifs
 // remain presentation-only; goal and zone paint geometry is unchanged.
 signText(rinkNames[a],MID,196,mix(edge,base,.35),2);
 for(const x of [MID-89,MID+89])landmark(a,x,197,mix(edge,base,.30),mix(edge,accent,.18));
 // Recessed goals with a net, painted steel posts and an ice shadow.
 for(let x of [42,WIDTH-42]){
  let s=x===42?-1:1;
  for(let i=0;i<=14;i++){
   let h=16-Math.floor(i/4);
   box(x+s*i,150-h,1,h*2+1,mix(0x86b5d4,edge,.35));
   for(let j=-h;j<=h;j++){
    const depth=i+j*.19;
    const mesh=((i+j)%3===0||(i-j)%3===0);
    p(x+s*i,146+j,mesh?mix(white,0x9ab8d0,i/28):mix(0x9bc6e2,0x365572,Math.max(0,depth*.053)));
   }
   p(x+s*i,146-h,0xd51f43);p(x+s*i,146+h,0xb32144);
  }
  for(let j of [-1,1]){
   line(x,146+j*16,x+s*13,146+j*13,0xdf2540);
   box(x-1,145+j*16,3,3,0x9e1534);box(x-1,144+j*16,3,2,0xff4b54);p(x,144+j*16,0xffb6a0)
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
   box(40,y-1,WIDTH-80,13,ink);box(40,y-1,WIDTH-80,1,mix(accent,steel,.45));box(40,y+11,WIDTH-80,1,0xc7d7e4)
 }
 // Unique venue-specific kick-plate livery outside the playable ice.
 for(const y of [54,236]){
   box(40,y,WIDTH-80,2,base);
   for(let x=42;x<WIDTH-41;x+=14+a*4){box(x,y,7,1,accent);if(a===3)box(x+7,y+1,6,1,third)}
 }
 save('arena'+a)
}
for(let a=0;a<4;a++)rink(a);
sheet(WIDTH,24*16);for(let a=0;a<4;a++)for(let i=0;i<4;i++){dy=(a*4+i)*24;crowd(a,i)}save('fans');
// This focused regeneration preserves existing cover, branding, kits, and all fantasy art.
if(process.argv.includes('--regional-rinks-only'))process.exit(0);

// Lowercase dot-matrix sign strip. Seven periods allow a seamless scroll over the full boards.
const glyph={m:['11011','10101','10101','10101','10101'],i:['1','0','1','1','1','1','1'],d:['0001','0001','0111','1001','1001','1001','0111'],l:['10','10','10','10','10','10','01'],e:['0110','1001','1111','1000','0111'],r:['1011','1100','1000','1000','1000'],o:['0110','1001','1001','1001','0110'],a:['1110','0001','0111','1001','0111'],u:['1001','1001','1001','1001','0111'],p:['1110','1001','1001','1001','1110','1000','1000'],c:['0111','1000','1000','1000','0111'],k:['1000','1000','1001','1010','1100','1010','1001'],'.':['1']};
sheet(700,22);
for(let r=0;r<2;r++){
 const label=r?'paddock.au':'middleroad.au',color=r?0xffcd68:0x4eecef;
 const length=[...label].reduce((v,c)=>v+glyph[c][0].length+1,0)-1;
 dy=r*11;
 box(0,0,700,11,0x0e2037);
 box(0,0,700,1,0x8094aa);box(0,1,700,1,0x263e57);box(0,10,700,1,0x58748e);
 for(let x=0;x<700;x+=100){
  box(x+1,2,1,8,0x213b55);p(x+1,2,0x9ab5c7);
  box(x+2,9,96,1,0x152d46)
 }
 for(let i=0;i<7;i++){
  let x=i*100+Math.round((100-length)/2),tint=white;
  for(let c of label){
   if(c==='.')tint=color;
   const rows=glyph[c],y=c==='p'?3:8-rows.length;
   rows.forEach((s,j)=>[...s].forEach((b,k)=>{if(b==='1')p(x+k,y+j,tint)}));
   x+=rows[0].length+1;
  }
  for(let j=-1;j<=1;j++)for(let y=3;y<8;y++)p((i*100+j*3+Math.floor((5-y)/2)+700)%700,y,j===0?color:mix(color,ink,.5));
 }
}
save('strips');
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
 const jersey=away?ice:primary, shade=mix(jersey,ink,away?.21:.29), bright=mix(jersey,white,away?.75:.40), trim=away?primary:secondary, pip=away?secondary:tertiary;
 const helm=away?white:mix(primary,black,.16), pants=mix(primary,navy,.62), sock=away?ice:mix(ice,primary,.16);
 const glove=mix(primary,black,.36), gloveHi=mix(primary,silver,.43);
 const skin=[0xf2ab72,0xf3b082,0xe7a577,0xc68355,0xac6949][t.id%5], low=mix(skin,0x6b2836,.42);
 const down=f>=10&&f<=12,up=f>=13,vertical=down||up,goalie=f>=7&&f<=9;
 const stride=vertical?(f-10)%3:f, crouch=f===5||f===8,charge=f===3,swing=f===4;
 const Y=crouch?4:stride===0?1:0, X=vertical?16:goalie?16:charge?14:crouch?18:transition===0?17:transition===2?15:16;
 const pal={'#':black,'n':navy,'g':graphite,'w':white,'h':helm,'v':mix(helm,white,.34),'i':ice,'s':silver,'b':shade,'J':jersey,'H':bright,'t':trim,'p':pip,'G':glove,'L':gloveHi,'f':skin,'o':low,'a':pants,'S':sock,'z':steel,'m':mix(helm,black,.43),'V':mix(helm,white,.74),'R':mix(gloveHi,white,.45),'c':0x81c3da};
 function boot(x,y,left){
   tile(x-(left?5:2),y-3,pal,left?['...####.','..#sgn#.','.######.','##nnnn#.','.swwss..','zzzzzz..']:['.####...','.#ngs#..','.######.','.#nnnn##','..sswws.','..zzzzzz']);
 }
 function leg(hip,knee,foot,back){
   const [x,y]=knee,[u,v]=foot;
   stroke(x,y,u,v-2,2,black);stroke(x,y,u,v-2,1,back?silver:sock);
   box(x-1,y,3,1,trim);line(x-1,y+1,x+1,y+1,primary);p(x,y+2,ice);
   stroke(hip,17+Y,x,y-1,3,black);stroke(hip,17+Y,x,y-1,2,back?navy:pants);
   line(hip-1,17+Y,x-1,y-1,back?graphite:gloveHi);
   box(x-1,y-1,3,1,secondary);
   p(x-1,y+2,white);p(x+1,y+2,steel);p(hip+1,18+Y,trim);p(hip,19+Y,mix(pants,white,.2));
   boot(u,v,vertical?u<16:back&&stride===1);
 }
 function mitt(x,y){
   tile(x-2,y-2,pal,['.###.','#RLL#','#Gtt#','#LzG#','.###.'])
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
  if(up)tile(x-5,y,pal,['..#######..','.#vVVvhhh#.','#vhhhhhhh#.', '#hhh##hhhh#','#mmhttthmm#','#nnnnnnnnn#','.#hggghhh#.','.#nsssnnh#.','..#######..']);
  else if(down||goalie)tile(x-5,y,pal,['..#######..','.#vVVvhhh#.','#vhhhhhhhn#','#hmnhhhmnh#','#mhhtttthhm#','#ncwwssscn#','#hof#f#foh#','.#offfffo#.','..#ofoo#...','...####....']);
  else tile(x-5,y,pal,['..######....','.#vVVvhh#...','#vhhhhhhn#..','#htpmhhhmh#.','#mhhtttthhm#','#nmmcswwsc##','.#hnof#ff#..','.#nnfoffff#.','..#nooof#...','...#####....']);
  // Helmet ear guards, vents and cage glint; reuse the exact silhouette.
  if(up){p(x-3,y+3,gloveHi);p(x+2,y+2,mix(helm,white,.32));p(x-1,y+6,trim)}
  else{p(x-3,y+2,bright);p(x+1,y+2,mix(helm,black,.3));p(x-3,y+4,trim);p(x+3,y+5,white)}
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
 if(!vertical)sleeve(X+4,10+Y,...right);
 tile(X-6,8+Y,pal,['..#########..','.#HHHHJJJHt#.','#HtJJJbbJJtb#','#HJJJJJJJJJb#','#bHHJJJJJJJb#','.bHJJJJJJJbb#','.bJJJHJJJJJb#','.bbJJJJJbJbb#','.btttttttttb#','.bpppppppppb#','.bJJJbbbbbbb#','..##########.']);
 // Shoulder cap seams and small underarm shadows keep the uniforms readable in motion.
 p(X-4,10+Y,trim);p(X-3,10+Y,pip);p(X+4,10+Y,trim);p(X+5,10+Y,pip);
 if(up){p(X-3,12+Y,bright);p(X+3,12+Y,shade)}
 else{p(X-4,14+Y,shade);p(X+4,15+Y,shade)}
 if(!up){
  if(t.pattern==='sash')for(let j=0;j<7;j++)box(X+3-j,10+j+Y,2,1,trim);
  if(t.pattern==='hoops')box(X-4,13+Y,10,2,trim);
  if(t.pattern==='chevron')for(let j=-4;j<=4;j++)p(X+j+1,14+Y-Math.floor(Math.abs(j)/2),trim);
  tile(X+(vertical?-2:0),11+Y,pal,['.ppp.','ptttp','.tpt.','..p..'])
  p(X+(vertical?-1:1),12+Y,mix(trim,white,.35))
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
require('./refresh-crest-monograms.cjs');
