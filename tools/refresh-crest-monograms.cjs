// Refresh crest letters from the current club roster, preserving the existing
// shield artwork/palettes and original two-initial convention.
const fs = require("node:fs");
const {execFileSync} = require("node:child_process");
const path = require("node:path");
const root = path.resolve(__dirname, "..");
const art = path.join(root, "art");
const crestPath = path.join(art, "crests.png");
const teams = JSON.parse(fs.readFileSync(path.join(root, "data", "teams.json"), "utf8"));
const rgba = (file) => execFileSync("magick", [file, "-depth", "8", "rgba:-"]);
const sheet = rgba(crestPath);
const font = rgba(path.join(art, "type.png"));
const W = 256, H = 224, FW = 576;
if (sheet.length !== W*H*4 || font.length !== FW*7*4 || teams.length !== 53)
  throw Error("Unexpected graphics or roster dimensions");
const paper = [245,255,255,255], ink = [19,41,74,255];
let count = 0;
for (const club of teams) {
  if (club.id < 0 || club.id >= 53) throw Error("Invalid team ID");
  const letters = club.full_name.toUpperCase().split(/\s+/).slice(0,2).map(word => word[0]);
  if (letters.length !== 2 || letters.some(c => !/^[A-Z]$/.test(c))) throw Error("Invalid crest initials");
  const x0 = club.id%8*32, y0 = Math.floor(club.id/8)*32;
  let dirty = false;
  for (let n=0;n<2;n++) for (let y=0;y<7;y++) for (let x=0;x<5;x++) {
    const i = ((y0+12+y)*W+x0+10+n*6+x)*4;
    const p = (y*FW+(letters[n].charCodeAt(0)-32)*6+x)*4;
    const current = Array.from(sheet.subarray(i,i+4));
    if (!current.every((v,k)=>v===ink[k]) && !current.every((v,k)=>v===paper[k]))
      throw Error("Crest interior changed for club "+club.id);
    const target = font[p+3] ? paper : ink;
    if (!current.every((v,k)=>v===target[k])) { sheet.set(target,i); dirty = true; }
  }
  if (dirty) count++;
}
if (count) {
  const rendered = execFileSync("magick", ["-size",W+"x"+H,"-depth","8","rgba:-","-strip","PNG32:-"], {input:sheet});
  fs.writeFileSync(crestPath, rendered);
}
console.log("Updated crest monograms: "+count);
