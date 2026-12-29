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
