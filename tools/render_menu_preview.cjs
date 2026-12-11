// Optional source/asset preview; does not execute the Windows application.
// Requires @napi-rs/canvas. Layout is exported by the real MainMenuModel.
const fs = require('fs');
const path = require('path');
const { createCanvas, loadImage, GlobalFonts } = require('@napi-rs/canvas');
const root = path.resolve(__dirname, '..');
const images = path.join(root, 'assets/shared/images');
const layout = JSON.parse(fs.readFileSync(path.join(root, 'validation/menu106-layout.json'), 'utf8'));
GlobalFonts.registerFromPath(path.join(root, 'assets/fonts/vcr.ttf'), 'menuVCR');

function frame(xml, name) {
  const raw = [...xml.matchAll(/<SubTexture\s+([^>]+)>/g)]
    .map(m => Object.fromEntries([...m[1].matchAll(/(\w+)="([^"]*)"/g)].map(a => [a[1], a[2]])))
    .find(a => a.name === name);
  if (!raw) throw new Error('Missing menu atlas frame: ' + name);
  const result = {};
  for (const [k, v] of Object.entries(raw)) result[k] = k === 'name' ? v : Number(v);
  result.fw = result.frameWidth || result.width;
  result.fh = result.frameHeight || result.height;
  result.fx = result.frameX || 0; result.fy = result.frameY || 0;
  return result;
}

function croppedStory(image) {
  const probe = createCanvas(image.width, image.height);
  const ctx = probe.getContext('2d');
  ctx.drawImage(image, 0, 0);
  const { data } = ctx.getImageData(0, 0, image.width, image.height);
  let left=image.width, top=image.height, right=0, bottom=0;
  for (let y=0; y<image.height; y++) for (let x=0; x<image.width; x++) {
    if (data[(y*image.width+x)*4+3] !== 0) {
      left=Math.min(left,x); top=Math.min(top,y); right=Math.max(right,x+1); bottom=Math.max(bottom,y+1);
    }
  }
  const idle=createCanvas(right-left,bottom-top), ic=idle.getContext('2d');
  ic.drawImage(image,left,top,idle.width,idle.height,0,0,idle.width,idle.height);
  const selected=createCanvas(idle.width,idle.height), sc=selected.getContext('2d');
  const pixels=ic.getImageData(0,0,idle.width,idle.height);
  for(let i=0;i<pixels.data.length;i+=4) {
    pixels.data[i]=255-pixels.data[i]; pixels.data[i+1]=255-pixels.data[i+1]; pixels.data[i+2]=255-pixels.data[i+2];
  }
  sc.putImageData(pixels,0,0);
  return {idle,selected};
}

async function render(selected, filename) {
  const canvas=createCanvas(1280,720), ctx=canvas.getContext('2d');
  ctx.fillStyle='#d9d89c';ctx.fillRect(0,0,1280,720);
  ctx.fillStyle='#b5af2e';
  for(let r=0;r<9;r++) for(let c=0;c<16;c++) if((r+c)%2) ctx.fillRect(c*80,r*80,80,80);
  ctx.globalCompositeOperation='multiply';ctx.globalAlpha=.22;
  ctx.drawImage(await loadImage(path.join(images,'menuDesat.png')),0,0,1280,720);
  ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';
  ctx.drawImage(await loadImage(path.join(images,'mainmenu106/boyfriend-dj.png')),662,184,530,530);

  if(selected!=='freeplay') {
    ctx.save();ctx.translate(490,250);ctx.lineJoin='round';
    const outline=(width,color)=>{
      ctx.lineWidth=width;ctx.strokeStyle=color;ctx.fillStyle='#fff';ctx.beginPath();
      ctx.moveTo(31,18);ctx.quadraticCurveTo(14,19,13,45);ctx.lineTo(7,78);ctx.quadraticCurveTo(5,100,26,87);
      ctx.lineTo(43,70);ctx.lineTo(77,70);ctx.lineTo(94,88);ctx.quadraticCurveTo(115,101,112,77);
      ctx.lineTo(105,45);ctx.quadraticCurveTo(103,19,86,18);ctx.quadraticCurveTo(60,9,31,18);ctx.fill();ctx.stroke();
    };
    outline(14,'#fff');outline(7,'#111');ctx.fillStyle='#111';ctx.fillRect(29,29,11,29);ctx.fillRect(20,38,29,11);
    for(const [x,y] of [[80,29],[93,42],[80,55],[67,42]]) {ctx.beginPath();ctx.arc(x,y,5,0,Math.PI*2);ctx.fill();}
    for(const [x,y] of [[49,66],[69,66]]) {ctx.beginPath();ctx.arc(x,y,7,0,Math.PI*2);ctx.fillStyle='#fff';ctx.fill();ctx.lineWidth=4;ctx.strokeStyle='#111';ctx.stroke();}
    ctx.restore();
  }
  if(selected!=='mods') {
    ctx.save();ctx.translate(490,400);ctx.beginPath();ctx.arc(62,62,53,0,Math.PI*2);
    ctx.fillStyle='#111';ctx.fill();ctx.lineWidth=8;ctx.strokeStyle='#fff';ctx.stroke();
    for(const radius of [43,35]) {ctx.beginPath();ctx.arc(62,62,radius,0,Math.PI*2);ctx.lineWidth=2;ctx.stroke();}
    ctx.fillStyle='#fff';for(const [x,y,r] of [[62,62,13],[39,31,3],[27,61,3],[87,38,3],[95,84,3]]) {ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();}
    ctx.fillStyle='#111';ctx.beginPath();ctx.arc(62,62,4,0,Math.PI*2);ctx.fill();ctx.restore();
  }

  for(const entry of layout) {
    const {name,box}=entry;
    if(name==='story_mode') {
      const story=croppedStory(await loadImage(path.join(images,'mainmenu106/story-mode.png')));
      const image=selected===name?story.selected:story.idle;
      const sx=entry.selectedWidth/image.width, sy=Math.min(sx,box.height/image.height);
      ctx.drawImage(image,box.x,box.y+(box.height-image.height*sy)/2,image.width*sx,image.height*sy);
    } else if(name==='codename_mods' || name==='back') {
      ctx.save();ctx.translate(box.x,box.y);
      ctx.lineWidth=5;ctx.strokeStyle='#111111';ctx.fillStyle=name==='back'?'#fff':'#d9d89c';
      ctx.beginPath();ctx.roundRect(3,3,box.width-6,box.height-6,11);ctx.fill();ctx.stroke();
      if(name==='back') {
        ctx.lineWidth=9;ctx.beginPath();ctx.moveTo(35,27);ctx.quadraticCurveTo(81,9,75,53);ctx.quadraticCurveTo(73,78,32,72);ctx.stroke();
        ctx.lineWidth=3;ctx.fillStyle='#111';ctx.beginPath();ctx.moveTo(19,65);ctx.lineTo(44,48);ctx.lineTo(40,81);ctx.closePath();ctx.fill();ctx.stroke();
      } else {
        ctx.font='25px menuVCR';ctx.textAlign='center';ctx.lineJoin='round';ctx.lineWidth=4;ctx.strokeStyle='#fff';ctx.fillStyle='#000';
        ctx.strokeText('CODENAME MODS',box.width/2,43);ctx.fillText('CODENAME MODS',box.width/2,43);
      }
      ctx.restore();
    } else {
      const xml=fs.readFileSync(path.join(images,'mainmenu/menu_'+name+'.xml'),'utf8');
      const idle=frame(xml,name+' idle0000'), focus=frame(xml,name+' selected0000');
      const actual=selected===name?focus:idle;
      let sx=entry.selectedWidth/focus.fw, sy=Math.min(sx,box.height/focus.fh);
      const side=name==='achievements'||name==='options';
      if(side) {sx=box.width/actual.fw;sy=box.height/actual.fh;}
      const x=side?box.x+(box.width-actual.fw*sx)/2:box.x;
      const y=box.y+(box.height-actual.fh*sy)/2;
      const image=await loadImage(path.join(images,'mainmenu/menu_'+name+'.png'));
      ctx.save();ctx.translate(x,y);ctx.scale(sx,sy);
      ctx.beginPath();ctx.rect(0,0,actual.fw,actual.fh);ctx.clip();
      ctx.drawImage(image,actual.x,actual.y,actual.width,actual.height,-actual.fx,-actual.fy,actual.width,actual.height);
      ctx.restore();
    }
  }
  ctx.font='16px menuVCR';ctx.textAlign='left';ctx.lineJoin='round';ctx.strokeStyle='#000';ctx.fillStyle='#fff';ctx.lineWidth=4;
  ctx.strokeText('Psych Engine v1.0.6',12,707);ctx.fillText('Psych Engine v1.0.6',12,707);
  fs.writeFileSync(filename,canvas.toBuffer('image/png'));
}
(async()=>{
  const destination=path.resolve(process.argv[2]||path.join(root,'docs/img'));
  fs.mkdirSync(destination,{recursive:true});
  await render('credits',path.join(destination,'PsychEngine-1.0.6-Menu.png'));
  await render('story_mode',path.join(root,'docs/img/MainMenu106-story.png'));
  console.log('Rendered layout and asset previews; these are not game execution screenshots.');
})().catch(e=>{console.error(e);process.exit(1)});
