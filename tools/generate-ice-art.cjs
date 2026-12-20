// Original 480 x 270 fixed-pixel ice hockey art. Node + ImageMagick.
const fs=require("node:fs"),{execFileSync}=require("node:child_process");
const teams=JSON.parse(fs.readFileSync("data/teams.json"));
let W,H,buf,dx=0,dy=0,seed=5;
const rand=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
const int=n=>Math.floor(rand()*n),pick=a=>a[int(a.length)];
function sheet(w,h){W=w;H=h;buf=Buffer.alloc(w*h*4);dx=dy=0}
function save(name){execFileSync('magick',['-size',W+'x'+H,'-depth','8','rgba:-','-strip','PNG32:art/'+name+'.png'],{input:buf})}
function mix(a,b,k){let v=0;for(let n of [16,8,0])v|=Math.round(((a>>n)&255)*(1-k)+((b>>n)&255)*k)<<n;return v}
function p(x,y,c){x=Math.round(x)+dx;y=Math.round(y)+dy;if(x<0||x>=W||y<0||y>=H||(W===480&&H===288&&(y<dy||y>=dy+24)))return;buf.writeUInt32BE(c*256+255,4*(x+y*W))}
function box(x,y,w,h,c){for(let i=0;i<w;i++)for(let j=0;j<h;j++)p(x+i,y+j,c)}
function line(x,y,a,b,c){let n=Math.max(Math.abs(a-x),Math.abs(b-y),1);for(let i=0;i<=n;i++)p(x+(a-x)*i/n,y+(b-y)*i/n,c)}
function oval(x,y,w,h,c,fill=true){for(let i=-w;i<=w;i++){let r=Math.round(h*Math.sqrt(1-i*i/(w*w)));if(fill)box(x+i,y-r,1,r*2+1,c);else {p(x+i,y-r,c);p(x+i,y+r,c)}}if(!fill)for(let j=-h;j<=h;j++){let r=Math.round(w*Math.sqrt(1-j*j/(h*h)));p(x-r,y+j,c);p(x+r,y+j,c)}}
const dark=0x071228,white=0xf7ffff,steel=0x7892ac,ink=0x0d223e;
const stands=[[0x104679,0x26d6ee,0xeda22f],[0x552049,0xff7765,0x5dbede],[0x174050,0x43d6ae,0xffc659]];
const faces=[0xffc89a,0xdf946b,0x995b45,0xffdfbc,0xb87550];
function crowd(a,f){
 seed=7216+a;const [base,accent,third]=stands[a];
 box(0,0,480,24,ink);
 for(let row=0;row<3;row++){
  const height=[1,7,14][row],tint=[.55,.32,.1][row];
  for(let x=-2+(row%2)*4;x<480;x+=8){
   let y=height+int(3), skin=mix(pick(faces),ink,tint),hair=pick([dark,0x683832,0x492c2b,0xe0994d,0x152748]),shirt=mix(pick([accent,third,base,base,0xe14a4f,0x479bdd,white,0x273457,0x9d579d,0x428e8a]),dark,tint),cap=int(3),fan=int(6),t=(int(4)+f)%4;
   if(fan===2&&t===1)y--;
   const trim=mix(shirt,white,.5);
   box(x,y+5,8,7,dark);box(x+1,y+4,6,6,shirt);box(x+2,y+4,4,1,trim);
   box(x+1,y+6,1,4,mix(shirt,dark,.48));box(x+4,y+6,2,1,trim);
   box(x+1,y,5,4,hair);box(x+2,y-1,3,1,hair);box(x+2,y+1,4,2,skin);box(x+3,y+3,2,1,skin);p(x+2,y+1,hair);p(x+5,y+2,mix(skin,dark,.32));
   if(!cap){box(x+1,y,5,1,shirt);box(x+2,y-1,3,1,shirt);box(x+1,y+1,5,1,trim)}
   if(fan===0||fan===3){let z=y+((t==0||t==1)?0:3);line(x+6,y+6,x+7,z,shirt);box(x+7,z,1,2,skin);if(!fan){box(x,z,1,6,shirt);p(x,z,skin);box(x,z-2,8,2,accent);box(x+2,z-2,2,2,white);box(x+6,z-2,2,2,white)}}
  }
 }
 for(let x of [[66,210,356],[112,254,397],[78,233,388]][a]){
  for(let y=0;y<24;y++){let n=4+(y>>3);box(x-n,y,n*2,1,y%4===1?0x56708e:0x19294a);if(y%8===3){p(x-n+1,y,0xffc564);p(x+n-2,y,0xffc564)}}
  line(x-7,0,x-10,22,0x83a8bd);line(x+5,0,x+8,22,0x83a8bd);
 }
 box(0,22,480,2,dark);box(0,21,480,1,0x738da7);
 for(let x=0;x<480;x+=24){box(x,16,1,7,0x829eb7);line(x+3,20,x+5,18,0x86a2bd)}
}
function rink(a){
 seed=350+a;
 const [base,accent,third]=stands[a];
 sheet(480,270);box(0,0,480,270,ink);
 // Perspective along the side stands and glass.
 for(let side=0;side<=1;side++)for(let y=42;y<254;y+=8)for(let j=0;j<3;j++){
  let x=side?477-6*j:2+6*j;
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
 const ice=[0xe7f7ff,0xf2f6ff,0xe6fbfb][a],edge=[0xb4d7ef,0xc5d5f3,0xb4dfe9][a];
 const inside=(x,y)=>Math.hypot(Math.max(0,43-x,x-437),Math.max(0,84-y,y-209))-26;
 for(let x=0;x<480;x++)for(let y=42;y<=253;y++){
  let d=inside(x,y);if(d>12)continue;
  let c=ink;
  if(d<=0){
   let g=Math.max(0,1+d/50),light=.04*Math.cos(x*.048+y*.026);
   c=mix(ice,edge,Math.max(0,Math.min(.9,Math.round((g*g*.55+light+rand()*.028)*24)/24)));
   if(d>-3)c=mix(c,0x6e9dc5,.23);
  }else if(d<=2)c=0xffc53e;
  else if(d<=6)c=d<4?white:0xb1c9db;
  else if(d<=8)c=d<7?base:accent;
  else if(d<=11)c=d<=10?0x577997:0x9fbacd;
  p(x,y,c);
 }
 // Rink paint and neutral zone marks.
 const red=0xe97b90, blue=0x4d95cf;
 for(let x of [42,438]){
  box(x,59,1,176,red);
  let s=x===42?1:-1;
  for(let i=0;i<19;i++){
   let h=i<8?17:Math.round(17*Math.sqrt(1-((i-8)/11)**2));
   box(x+s*i,146-h,1,2*h+1,0x94d4ef);p(x+s*i,146-h,red);p(x+s*i,146+h,red)
  }
  box(x+s*19,140,1,13,red);
  for(let y of [128,164])line(x,y,x-s*22,y+(y<146?-10:10),0xe9a1aa)
 }
 for(let x of [173,307]){box(x-1,59,3,176,blue);box(x,59,1,176,0x81bde3)}
 box(238,59,5,176,0xde6982);
 for(let y=59;y<234;y+=6)box(239,y,3,3,0xffd0d6);
 for(let x of [102,378])for(let y of [103,189]){
  oval(x,y,23,22,red,false);
  for(let s of [-1,1])for(let m of [-1,1]){
   line(x+s*6,y+m*3,x+s*11,y+m*3,red);line(x+s*6,y+m*3,x+s*6,y+m*7,red);
   line(x+s*4,y+m*22,x+s*4,y+m*25,red);
  }
  oval(x,y,3,2,red);line(x-2,y,x+2,y,0xd74b64)
 }
 for(let x of [187,293])for(let y of [103,189])oval(x,y,3,2,0xdc6578);
 oval(240,146,29,28,blue,false);oval(240,146,27,26,0x9ac5df,false);
 // In-ice slanted 2B monogram
 oval(240,146,21,20,0xd3ecfa);
 const logo=['01111011110','10001010001','00001010001','00110011110','01000010001','10000010001','11111011110'];
 for(let i=0;i<7;i++)for(let j=0;j<11;j++)if(logo[i][j]==='1')box(226+j*3-Math.floor(i/2),136+i*3,3,3,j<5?0x80aecc:0x6797b9);
 oval(240,146,2,2,blue);
 // Fine skate cuts and light caught by the ice.
 for(let i=0;i<1120;i++){
   let x=18+int(444),y=59+int(176),len=3+int(23),slope=rand()-.5,curve=(rand()-.5)*.02,bright=int(2);
   for(let j=0;j<len;j++){
    let u=x+j,v=Math.round(y+j*slope+j*j*curve);
    if(inside(u,v)<-1&&int(6)>0){let k=(v*480+u)*4;let old=buf.readUIntBE(k,3);p(u,v,mix(old,bright?white:0x73a2c8,bright?.38:.09))}
   }
 }
 // Recessed goals with a net, painted steel posts and an ice shadow.
 for(let x of [42,438]){
  let s=x===42?-1:1;
  for(let i=0;i<=14;i++){
   let h=16-Math.floor(i/4);
   box(x+s*i,149-h,1,h*2+1,0x87adc8);
   for(let j=-h;j<=h;j++)p(x+s*i,146+j,(i+j)%4===0||(i-j)%4===0?0xf6ffff:0x7298b3);
   p(x+s*i,146-h,0xd51f43);p(x+s*i,146+h,0xb32144);
  }
  for(let j of [-1,1]){
   line(x,146+j*16,x+s*13,146+j*13,0xdf2540);
   box(x-1,145+j*16,3,3,0x9e1534);box(x-1,144+j*16,3,2,0xff4b54)
  }
  box(x+s*14,133,1,27,0xac3650);box(x,129,1,33,0xe52646);box(x-s,130,1,31,0xff8c85)
 }
 for(let x of [10,469])for(let y=86;y<227;y+=22)box(x-2,y,5,1,0x6492a9);
 for(let y of [43,238]){
   box(40,y-1,400,13,ink);box(40,y-1,400,1,accent);box(40,y+11,400,1,0x8facc6)
 }
 save('arena'+a)
}
for(let a=0;a<3;a++)rink(a);
sheet(480,24*12);for(let a=0;a<3;a++)for(let i=0;i<4;i++){dy=(a*4+i)*24;crowd(a,i)}save('fans');
// Lowercase dot-matrix sign strip. Four repeat periods plus one for a seamless window.
const glyph={m:['11011','10101','10101','10101','10101'],i:['1','0','1','1','1','1','1'],d:['0001','0001','0111','1001','1001','1001','0111'],l:['10','10','10','10','10','10','01'],e:['0110','1001','1111','1000','0111'],r:['1011','1100','1000','1000','1000'],o:['0110','1001','1001','1001','0110'],a:['1110','0001','0111','1001','0111'],u:['1001','1001','1001','1001','0111'],p:['1110','1001','1001','1001','1110','1000','1000'],c:['0111','1000','1000','1000','0111'],k:['1000','1000','1001','1010','1100','1010','1001'],'.':['1']};
sheet(500,22);
for(let r=0;r<2;r++){
 const label=r?'paddock.au':'middleroad.au',color=r?0xffcd68:0x4eecef;
 const length=[...label].reduce((v,c)=>v+glyph[c][0].length+1,0)-1;
 dy=r*11;
 box(0,0,500,11,0x09172e);
 box(0,0,500,1,0x243a57);box(0,10,500,1,dark);
 for(let i=0;i<5;i++){
  let x=i*100+Math.round((100-length)/2),tint=white;
  for(let c of label){
   if(c==='.')tint=color;
   const rows=glyph[c],y=c==='p'?3:8-rows.length;
   rows.forEach((s,j)=>[...s].forEach((b,k)=>{if(b==='1')p(x+k,y+j,tint)}));
   x+=rows[0].length+1;
  }
  for(let j=-1;j<=1;j++)for(let y=3;y<8;y++)p((i*100+j*3+Math.floor((5-y)/2)+500)%500,y,j===0?color:mix(color,ink,.5));
 }
}
save('strips');
// Sprite coordinates relative to the skater's 32x32 frame. The ice contact point is (16,27).
sheet(32*16,32*2*teams.length);
const navy=0x101a34,black=0x050e20,graphite=0x30405a,silver=0xb7d7e6,ice=0xe9f6ff;
function stroke(x,y,a,b,w,c){let n=Math.max(1,Math.abs(a-x),Math.abs(b-y));for(let i=0;i<=n;i++)oval(Math.round(x+(a-x)*i/n),Math.round(y+(b-y)*i/n),w,w,c)}
function tile(u,v,pal,rows){rows.forEach((s,y)=>[...s].forEach((char,x)=>{if(pal[char]!==undefined)p(x+u,y+v,pal[char])}))}
function skater(t,away,f){
 dx=f*32;dy=(t.id*2+away)*32;
 let [primary,secondary]=t.colors.map(c=>parseInt(c.slice(1),16));
 const lum=c=>.299*(c>>16)+.587*((c>>8)&255)+.114*(c&255);
 if(lum(primary)>160)primary=lum(secondary)<145?secondary:mix(primary,ink,.55);
 if(Math.abs(lum(primary)-lum(secondary))<48)secondary=mix(secondary,white,.5);
 const jersey=away?ice:primary, shade=mix(jersey,ink,away?.25:.39), bright=mix(jersey,white,away?.85:.33), trim=away?primary:secondary, pip=away?secondary:white;
 const helm=away?white:mix(primary,black,.16), pants=mix(primary,navy,.62), sock=away?ice:mix(ice,primary,.16);
 const glove=mix(primary,black,.47), gloveHi=mix(primary,silver,.36);
 const skin=[0xf2ab72,0xf3b082,0xe7a577,0xc68355,0xac6949][t.id%5], low=mix(skin,0x6b2836,.42);
 const down=f>=10&&f<=12,up=f>=13,vertical=down||up,goalie=f>=7&&f<=9;
 const stride=vertical?(f-10)%3:f, crouch=f===5||f===8,charge=f===3,swing=f===4;
 const Y=crouch?4:stride===0?1:0, X=vertical?16:goalie?16:charge?14:crouch?18:16;
 const pal={'#':black,'n':navy,'g':graphite,'w':white,'h':helm,'v':mix(helm,white,.34),'i':ice,'s':silver,'b':shade,'J':jersey,'H':bright,'t':trim,'p':pip,'G':glove,'L':gloveHi,'f':skin,'o':low,'a':pants,'S':sock,'z':steel};
 function boot(x,y,left){
   tile(x-(left?5:2),y-3,pal,left?['...####.','..#ggn#.','.######.','##nnnn#.','.sssss..','zzzzzz..']:['.####...','.#ngg#..','.######.','.#nnnn##','..sssss.','..zzzzzz']);
 }
 function leg(hip,knee,foot,back){
   const [x,y]=knee,[u,v]=foot;
   stroke(x,y,u,v-2,2,black);stroke(x,y,u,v-2,1,back?silver:sock);
   box(x-1,y,3,1,trim);line(x-1,y+1,x+1,y+1,primary);
   stroke(hip,17+Y,x,y-1,3,black);stroke(hip,17+Y,x,y-1,2,back?navy:pants);
   line(hip-1,17+Y,x-1,y-1,back?graphite:gloveHi);
   box(x-1,y-1,3,1,secondary);boot(u,v,vertical?u<16:back&&stride===1);
 }
 function mitt(x,y){
   tile(x-2,y-2,pal,['.###.','#LLG#','#GtG#','#GGG#','.###.'])
 }
 function sleeve(x,y,k,l,u,v){
   stroke(x,y,k,l,3,black);stroke(k,l,u,v,2,black);
   stroke(x,y,k,l,2,shade);stroke(k,l,u,v,1,jersey);
   line(x-1,y-1,k-1,l-1,jersey);box(x-1,y-2,3,1,bright);
   box(k-2,l-1,4,1,trim);box(k-2,l,4,1,pip);mitt(u,v)
 }
 function stick(x,y,u,v,bx,by){
   line(x-1,y,u-1,v,black);line(x+1,y,u+1,v,black);line(x,y,u,v,0xb48150);
   line(x,y,x+Math.round((u-x)*.2),y+Math.round((v-y)*.2),black);
   stroke(u,v,bx,by,1,black);line(u,v,bx,by,graphite);p(bx,by,silver)
 }
 function helmet(x,y){
  if(up)tile(x-5,y,pal,['..#######..','.#vvvvhhh#.','#vhhhhhhh#.', '#hhh##hhhh#','#hhhhhvvhh#','#nnnnnnnnn#','.#hggghhh#.','.#nsssnnh#.','..#######..']);
  else if(down||goalie)tile(x-5,y,pal,['..#######..','.#vvvvhhh#.','#vhhhhhhhn#','#hhnnhhnhh#','#hhhhhhhhhh#','#nsssssssn#','#hof#f#foh#','.#offfffo#.','..#ofoo#...','...####....']);
  else tile(x-5,y,pal,['..######....','.#vvvvhh#...','#vhhhhhhn#..','#hhnnhhhhh#.','#hhhhhhhhhh#','#nhhssssss##','.#hnof#ff#..','.#nnfoffff#.','..#nooof#...','...#####....']);
  if(goalie)tile(x-3,y+5,pal,['#######','#s#g#s#','#ggggg#','#s#s#s#','.#####.']);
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
    boot(x,27,sign<0);tile(x-3,18,pal,['.#####.','#swwws#','#sttts#','#siiis#','#szzzs#','#siiis#','#szzzs#','#sttts#','.#####.']);
   }
  }
 }else{
  const legs=vertical?[[[12,21],[12,27],[20,21],[20,27]],[[11,21],[7,25],[18,21],[17,27]],[[14,21],[15,27],[21,21],[25,25]]]:
   [[[11,21],[9,27],[21,21],[18,27]],[[9,21],[5,25],[19,21],[16,27]],[[14,21],[13,27],[22,20],[23,25]],[[12,20],[8,27],[20,21],[18,27]],[[11,20],[6,25],[21,21],[20,27]],[[10,22],[6,27],[21,23],[20,27]]];
  let [k1,b1,k2,b2]=legs[stride];leg(X-3,k1,b1,true);leg(X+3,k2,b2,false)
 }
 let left=[X-6,14+Y,X-3,16+Y],right=[X+7,12+Y,X+6,16+Y];
 if(charge){left=[7,11,7,8];right=[20,12,15,12]}
 if(swing){left=[15,15,21,13];right=[24,10,26,8]}
 if(crouch){left=[10,17,13,19];right=[25,15,26,16]}
 if(vertical){left=[8,13+Y,8,17+Y];right=[24,13+Y,23,17+Y]}
 if(goalie){left=f===9?[8,10,7,6]:[8,13+Y,7,15+Y];right=[23,13+Y,24,16+Y]}
 if(!vertical)sleeve(X+4,10+Y,...right);
 tile(X-6,8+Y,pal,['..#########..','.#HHHHJJJJJ#.','#HJJJJJJJJJb#','#JJJJJJJJJJb#','#bJJJJJJJJJb#','.bJJJJJJJJJb#','.bJJJJJJJJJb#','.bJJJJJJJJbb#','.btttttttttb#','.bpppppppppb#','.bbbbbbbbbbb#','..##########.']);
 if(!up){
  if(t.pattern==='sash')for(let j=0;j<7;j++)box(X+3-j,10+j+Y,2,1,trim);
  if(t.pattern==='hoops')box(X-4,13+Y,10,2,trim);
  if(t.pattern==='chevron')for(let j=-4;j<=4;j++)p(X+j+1,14+Y-Math.floor(Math.abs(j)/2),trim);
  tile(X+(vertical?-2:0),11+Y,pal,['.ppp.','ptttp','.tpt.','..p..'])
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
  tile(left[2]-4,left[3]-4,pal,['..####..','.#ssww#.','#sztzsw#','#szgzzw#','#szzzsw#','.#stts#.','..####..']);
  tile(right[2]-2,right[3]-3,pal,['#####','#www#','#sts#','#sss#','#wiw#','#####'])
 }
}
for(const t of teams)for(let a=0;a<2;a++)for(let f=0;f<16;f++)skater(t,a,f);
save('kits');
