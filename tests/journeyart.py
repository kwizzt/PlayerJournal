"""Draws the pictures of the Journey tab: python3 journeyart.py ADDON_DIR (needs playwright)"""
import sys, io, base64
from PIL import Image
from playwright.sync_api import sync_playwright
JS=r"""
const D={};
const sheet=(name,w,h,draw,k=8)=>{const v=document.createElement('canvas');v.width=w*k;v.height=h*k;const g=v.getContext('2d');g.scale(k,k);draw(g,w,h);D[name]=[v.toDataURL('image/png'),w,h]};
const mid=draw=>(g,w,h)=>{g.translate(w/2,h/2);g.scale(w/26,w/26);g.lineJoin='round';draw(g)};
// V runs across a line and U along it, so that every column is the same.
const across=f=>(g,w,h)=>{for(let y=0;y<h;y+=.125){g.fillStyle=`rgba(255,255,255,${f(Math.abs((y+.0625)/h*2-1))})`;g.fillRect(0,y,w,.125)}};
const round=f=>(g,w,h)=>{const r=w/2,q=g.createRadialGradient(r,r,0,r,r,r);for(let i=0;i<=40;i++)q.addColorStop(i/40,`rgba(255,255,255,${f(i/40)})`);g.fillStyle=q;g.fillRect(0,0,w,h)};
sheet('line',8,32,across(d=>Math.min(1,Math.max(0,(1-d)*3.2))));
sheet('soft',8,32,across(d=>Math.pow(1-d,2.4)));
sheet('glow',64,64,round(d=>Math.pow(1-d,2.6)));
sheet('dot',32,32,g=>{g.fillStyle='#fff';g.beginPath();g.arc(16,16,14.6,0,7);g.fill()});
sheet('ring',64,64,g=>{g.strokeStyle='#fff';g.lineWidth=4;g.beginPath();g.arc(32,32,28.5,0,7);g.stroke()});
sheet('face',64,64,g=>{g.strokeStyle='#120805';g.lineWidth=8;g.beginPath();g.arc(32,32,27.500,0,7);g.stroke();g.strokeStyle='#c9a24a';g.lineWidth=4;g.beginPath();g.arc(32,32,27,0,7);g.stroke();g.strokeStyle='rgba(255,240,190,.7)';g.lineWidth=1.2;g.beginPath();g.arc(32,32,28,3.4,5.9);g.stroke()});
sheet('shade',256,128,(g,w,h)=>{g.scale(w,h);const q=g.createRadialGradient(.5,.5,.32,.5,.5,.78);q.addColorStop(0,'rgba(5,3,6,0)');q.addColorStop(1,'rgba(5,3,6,.85)');g.fillStyle=q;g.fillRect(0,0,1,1);const t=g.createLinearGradient(0,0,0,.22);t.addColorStop(0,'rgba(5,3,6,.7)');t.addColorStop(1,'rgba(5,3,6,0)');g.fillStyle=t;g.fillRect(0,0,1,.22)},2);
sheet('skull',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=3;g.fillStyle='#f4ead2';g.beginPath();g.moveTo(-5,10);g.lineTo(-5,6);g.bezierCurveTo(-13,3,-11,-10,0,-10);g.bezierCurveTo(11,-10,13,3,5,6);g.lineTo(5,10);g.closePath();g.stroke();g.fill();g.fillStyle='#1c0b08';g.beginPath();g.ellipse(-4.2,-.2,2.7,3,.2,0,7);g.ellipse(4.2,-.2,2.7,3,-.2,0,7);g.fill();g.beginPath();g.moveTo(0,3);g.lineTo(-1.4,5.6);g.lineTo(1.4,5.6);g.fill();g.fillRect(-2.4,7,.9,3);g.fillRect(1.5,7,.9,3)}));
sheet('swords',64,64,mid(g=>{for(const r of[-1,1]){g.save();g.scale(r,1);g.rotate(.78);g.translate(0,.8);g.strokeStyle='#120805';g.lineWidth=3;g.fillStyle='#e9edf2';g.beginPath();g.moveTo(-1.6,5);g.lineTo(-1.6,-10);g.lineTo(0,-13);g.lineTo(1.6,-10);g.lineTo(1.6,5);g.closePath();g.stroke();g.fill();g.fillStyle='#e0a93a';g.beginPath();g.rect(-4.5,5,9,2.2);g.rect(-1.1,7,2.2,4.5);g.stroke();g.fill();g.restore()}}));
sheet('gate',64,64,mid(g=>{g.translate(0,1.5);g.strokeStyle='#120805';g.lineWidth=3;g.fillStyle='#b9a98a';g.beginPath();g.moveTo(-10,9);g.lineTo(-10,-2);g.bezierCurveTo(-10,-14,10,-14,10,-2);g.lineTo(10,9);g.closePath();g.stroke();g.fill();const q=g.createRadialGradient(0,1,0,0,1,9);q.addColorStop(0,'#bfe0ff');q.addColorStop(.5,'#4a7fd0');q.addColorStop(1,'#152348');g.fillStyle=q;g.beginPath();g.moveTo(-6,9);g.lineTo(-6,-1);g.bezierCurveTo(-6,-9,6,-9,6,-1);g.lineTo(6,9);g.closePath();g.fill()}));
sheet('tomb',64,64,mid(g=>{g.strokeStyle='#101418';g.lineWidth=3;g.fillStyle='#aab8c4';g.beginPath();g.moveTo(-7,10);g.lineTo(-7,-3);g.bezierCurveTo(-7,-13,7,-13,7,-3);g.lineTo(7,10);g.closePath();g.stroke();g.fill();g.fillStyle='#4a5661';g.fillRect(-1.2,-7,2.4,11);g.fillRect(-4,-4,8,2.3)}));
sheet('arrow',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=3;g.beginPath();g.moveTo(0,-11);g.lineTo(7.5,9);g.lineTo(0,4.800);g.lineTo(-7.5,9);g.closePath();g.stroke();const q=g.createLinearGradient(-7,0,7,0);q.addColorStop(0,'#fff0b8');q.addColorStop(.5,'#ffd45e');q.addColorStop(1,'#d9962a');g.fillStyle=q;g.fill()}));
sheet('play',64,64,mid(g=>{g.fillStyle='#ffd45e';g.strokeStyle='#120805';g.lineWidth=2.5;g.beginPath();g.moveTo(-5,-8);g.lineTo(9,0);g.lineTo(-5,8);g.closePath();g.stroke();g.fill()}));
sheet('pause',64,64,mid(g=>{g.fillStyle='#ffd45e';g.strokeStyle='#120805';g.lineWidth=2.5;for(const x of[-7,2]){g.beginPath();g.rect(x,-8,5,16);g.stroke();g.fill()}}));
sheet('knob',32,64,(g,w,h)=>{g.lineWidth=3;g.strokeStyle='#120805';g.fillStyle='#fff';g.beginPath();g.roundRect(4,4,24,56,5);g.fill();g.stroke();g.fillStyle='rgba(0,0,0,.35)';g.fillRect(12,18,2.5,28);g.fillRect(18,18,2.5,28)});
const stone=(g,fill)=>{g.strokeStyle='#120805';g.lineWidth=3;g.fillStyle=fill;g.beginPath();g.ellipse(0,0,8.6,10.2,.25,0,7);g.stroke();g.fill()};
const spiral=(g,r,turns,w,c)=>{g.strokeStyle=c;g.lineWidth=w;g.lineCap='round';g.beginPath();for(let i=0;i<=80;i++){const a=i/80*turns*6.283,q=r*(1-i/80*.92);g.lineTo(Math.cos(a)*q,Math.sin(a)*q)}g.stroke()};
sheet('hearth',64,64,mid(g=>{stone(g,'#cfc6b4');g.fillStyle='rgba(90,75,55,.35)';g.beginPath();g.ellipse(1.6,2.2,6.6,7.6,.25,0,7);g.fill();spiral(g,5.8,2,2.1,'#1f6fb8');spiral(g,5.6,2,1,'#8fe4ff')}));
sheet('portal',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=3;const q=g.createRadialGradient(0,0,0,0,0,11);q.addColorStop(0,'#f4e6ff');q.addColorStop(.45,'#9a63f0');q.addColorStop(1,'#2a1160');g.fillStyle=q;g.beginPath();g.ellipse(0,0,7.4,11,0,0,7);g.stroke();g.fill();g.strokeStyle='#e0c4ff';g.lineWidth=1.6;g.beginPath();g.ellipse(0,0,6.6,10.2,0,0,7);g.stroke()}));
sheet('teleport',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=3;const q=g.createRadialGradient(0,0,0,0,0,10);q.addColorStop(0,'#c9a8ff');q.addColorStop(1,'#3b1c86');g.fillStyle=q;g.beginPath();g.arc(0,0,10,0,7);g.stroke();g.fill();spiral(g,8,1.6,1.7,'#f0e2ff')}));
sheet('summon',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=3;g.fillStyle='#3a0d4e';g.beginPath();g.arc(0,0,10.2,0,7);g.stroke();g.fill();g.strokeStyle='#e58cff';g.lineWidth=1.3;g.beginPath();g.arc(0,0,8.4,0,7);g.stroke();g.beginPath();for(let i=0;i<=5;i++){const a=-1.571+i*2*6.283/5;g.lineTo(Math.cos(a)*8.2,Math.sin(a)*8.2)}g.stroke()}));
sheet('boat',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=2.6;const part=(c,d)=>{g.fillStyle=c;g.beginPath();d();g.closePath();g.stroke();g.fill()};part('#6b4524',()=>g.rect(-.8,-11,1.6,16));part('#f3e7c8',()=>{g.moveTo(1.6,-10);g.quadraticCurveTo(10,-4,9,3);g.lineTo(1.6,3)});part('#e3d2a6',()=>{g.moveTo(-1.6,-8);g.quadraticCurveTo(-8,-3,-8,3);g.lineTo(-1.6,3)});part('#8a5a2c',()=>{g.moveTo(-11,4.6);g.lineTo(11,4.6);g.quadraticCurveTo(9,11,5,11);g.lineTo(-6,11);g.quadraticCurveTo(-10,10,-11,4.6)});g.fillStyle='#d9a441';g.fillRect(-9.6,6,19,1.1)}));
sheet('zeppelin',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=2.6;const part=(c,d)=>{g.fillStyle=c;g.beginPath();d();g.closePath();g.stroke();g.fill()};part('#7d3a24',()=>{g.moveTo(-8,-3);g.lineTo(-12,-8.5);g.lineTo(-12,2.5)});part('#7a5230',()=>{g.moveTo(-5,5.5);g.lineTo(5.5,5.5);g.lineTo(4,10.5);g.lineTo(-3.8,10.5)});part('#c0562f',()=>g.ellipse(.8,-3,11,6.4,0,0,7));g.strokeStyle='#f0c070';g.lineWidth=1.1;for(const x of[3.2,7.4]){g.beginPath();g.ellipse(.8,-3,x,6.2,0,0,7);g.stroke()}}));
sheet('flight',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=2.4;const part=(c,d)=>{g.fillStyle=c;g.beginPath();d();g.closePath();g.stroke();g.fill()};for(const r of[-1,1]){g.save();g.scale(r,1);part('#e8d6ae',()=>{g.moveTo(1,-3.5);g.quadraticCurveTo(6,-9,12,-3.5);g.lineTo(11.4,1.6);g.lineTo(9.2,.2);g.lineTo(8.4,3.4);g.lineTo(6.2,1.6);g.lineTo(4.8,4.4);g.lineTo(1,3)});g.restore()}part('#a8713a',()=>{g.moveTo(-2.2,-4);g.lineTo(2.2,-4);g.lineTo(2,5);g.lineTo(3.2,10.5);g.lineTo(0,8.6);g.lineTo(-3.2,10.5);g.lineTo(-2,5)});part('#fff6dc',()=>g.ellipse(0,-6,2.8,3.2,0,0,7));part('#e0a02e',()=>{g.moveTo(-1.3,-8.6);g.lineTo(0,-11.6);g.lineTo(1.3,-8.6)})}));
sheet('tram',64,64,mid(g=>{g.strokeStyle='#120805';g.lineWidth=2.6;const part=(c,d)=>{g.fillStyle=c;g.beginPath();d();g.closePath();g.stroke();g.fill()};part('#8d949c',()=>g.roundRect(-10,-8,20,13,3));part('#ffd98a',()=>g.rect(-7,-5,5.6,5));part('#ffd98a',()=>g.rect(1.4,-5,5.6,5));for(const x of[-5.5,5.5])part('#4a4f55',()=>g.arc(x,7,2.8,0,7));g.fillStyle='#b8792f';g.fillRect(-9.4,2,18.8,1.6)}));
sheet('swirl',128,128,(g,w)=>{g.translate(w/2,w/2);g.lineCap='round';for(let arm=0;arm<3;arm++)for(let i=0;i<70;i++){const p=i/70,a=arm*2.094+p*4.4,r=60*(1-p*.9);g.fillStyle=`rgba(255,255,255,${.5*Math.sin(Math.PI*Math.min(1,p*1.1+.02))})`;g.beginPath();g.arc(Math.cos(a)*r,Math.sin(a)*r,1.2+3.4*p,0,7);g.fill()}const q=g.createRadialGradient(0,0,0,0,0,26);q.addColorStop(0,'rgba(255,255,255,.75)');q.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=q;g.beginPath();g.arc(0,0,26,0,7);g.fill()},4);
D
"""
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/opt/pw-browsers/chromium'); page=b.new_page()
    for name,(url,w,h) in page.evaluate('()=>{'+JS.rstrip()[:-1]+'return D}').items():
        i=Image.open(io.BytesIO(base64.b64decode(url.split(',')[1]))).convert('RGBA')
        # Smaller with the color of see-through parts left out of the mix, or edges turn dark.
        i=i.convert('RGBa').resize((w,h),Image.LANCZOS).convert('RGBA')
        i.save(f'{sys.argv[1]}/journey/{name}.tga')
    b.close()
