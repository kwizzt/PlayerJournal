"""Draws the Journey tab as the simulated game laid it out: python3 drawjourney.py OUTDIR MAP.jpg (a picture for the continent)"""
import lupa.lua51 as lupa, os, sys, re, io, base64, json
from PIL import Image, ImageDraw, ImageFilter
from playwright.sync_api import sync_playwright
T=os.path.dirname(os.path.abspath(__file__)); D=os.path.dirname(T); OUT,MAP=sys.argv[1:3]; only=sys.argv[3:]; os.makedirs(OUT,exist_ok=True)
files=[l.strip() for l in open(D+'/PlayerJournal.toc') if l.strip().endswith('.lua')]
art=Image.open(MAP).convert('RGB')
def data(i): b=io.BytesIO(); i.save(b,'PNG'); return 'data:image/png;base64,'+base64.b64encode(b.getvalue()).decode()
def load(scene):
    L=lupa.LuaRuntime(unpack_returned_tuples=True); L.execute(open(T+'/mock.lua').read()); G=L.globals()
    G.FILES=L.table(*files); G.SRC=L.table(*[open(D+'/'+f).read() for f in files]); G.SCENE=scene
    G.MEASURE=lambda f:max(measure(re.sub(r'\|A.*?\|a|\|T.*?\|t','##',re.sub(r'\|c[0-9a-f]{8}|\|r','',l)),10 if 'Small' in str(rawget(f,'__font')) else 16 if 'Large' in str(rawget(f,'__font')) else 12) for l in str(rawget(f,'__text')).split('\n')); rawget=L.eval('function(t,k) return rawget(t,k) end')
    L.execute('local mt = getmetatable(UIParent) local old = mt.__index mt.__index = function(t, k) if k == "GetStringWidth" then return function(s) return MEASURE(s) end end return old(t, k) end'); L.execute(open(T+'/journeyscene.lua').read()); return L,G
images={}
def picture(a,G):
    a=str(a)
    if a in images: return a
    m=re.search(r'PlayerJournal\\(.*\.tga)',a)
    if m: i=Image.open(D+'/'+m[1].replace('\\','/')).convert('RGBA')
    elif a.isdigit():
        n=int(a); mp,k=n//100,n%100-1; i=Image.new('RGBA',(256,256))
        if mp<1010: whole=art.resize((912,490),Image.LANCZOS).convert('RGBA'); c=k%4; r=k//4
        else:
            z=next(z for z in G.W.zones.values() if z[1]==mp); W,H=art.size
            whole=art.crop((int(z[3]*W),int(z[5]*H),int(z[4]*W),int(z[6]*H))).resize((1002,668),Image.LANCZOS).convert('RGBA')
            s=Image.new('L',(1002,668),0); ImageDraw.Draw(s).rectangle((25,25,977,643),fill=255); whole.putalpha(s.filter(ImageFilter.GaussianBlur(12))); c=k%4; r=k//4
        i.paste(whole.crop((c*256,r*256,min(whole.width,c*256+256),min(whole.height,r*256+256))),(0,0))
    elif a.startswith('classicon-'):
        col={'mage':'#3fc7eb','warrior':'#c69b6d','priest':'#ffffff','rogue':'#fff468','hunter':'#aad372','paladin':'#f48cba','druid':'#ff7c0a','warlock':'#8788ee'}[a[10:]]
        i=Image.new('RGBA',(64,64),'#201810'); d=ImageDraw.Draw(i); d.rectangle((6,6,58,58),fill=col); d.polygon([(32,14),(48,32),(32,50),(16,32)],fill='#201810')
    else: i=Image.new('RGBA',(8,8),(150,150,150,255))
    images[a]=data(i); return a
def export(L,G):
    rg=L.eval('function(t,k) return rawget(t,k) end'); key=L.eval('function(t) return tostring(t) end'); memo={}; scales={}
    def par(f): return rg(f,'__parent')
    def scale(f):
        k=key(f)
        if k not in scales: scales[k]=(rg(f,'__scale') or 1)*(scale(par(f)) if par(f) is not None else 1)
        return scales[k]
    small=lambda f:'Small' in (rg(f,'__font') or '')
    def fsize(f): n=rg(f,'__font') or ''; return 20 if 'Huge' in n else 10 if small(f) else 16 if 'Large' in n else 12
    plain=lambda s:re.sub(r'\|A.*?\|a|\|T.*?\|t','##',re.sub(r'\|c[0-9a-f]{8}|\|r','',s))
    def solve(f):
        k=key(f)
        if k in memo: return memo[k]
        a=rg(f,'__all')
        if a is not None: memo[k]=solve(a); return memo[k]
        if k==key(G.UIParent): memo[k]=(0,0,980,660); return memo[k]
        s=scale(f); w=(rg(f,'__w') or 0)*s; h=(rg(f,'__h') or 0)*s; pts=rg(f,'__points')
        if rg(f,'__kind')=='FontString':
            t=plain(str(rg(f,'__text') or '')).split('\n'); w=max(measure(l,fsize(f)) for l in t); h=len(t)*fsize(f)*1.2+(len(t)-1)*(4 if rg(f,'__spacing') else 0)
        if rg(f,'__tpl')=='WowStyle1DropdownTemplate': h=25
        if pts is None: memo[k]=(0,0,w,h); return memo[k]
        xs,ys={},{}
        for _,p in pts.items():
            q=solve(p[2]) if p[2] is not None else (0,0,980,660); rp,me=p[3],p[1]
            x=(q[0] if 'LEFT' in rp else q[2] if 'RIGHT' in rp else (q[0]+q[2])/2)+p[4]*s; y=(q[1] if 'TOP' in rp else q[3] if 'BOTTOM' in rp else (q[1]+q[3])/2)-p[5]*s
            xs['l' if 'LEFT' in me else 'r' if 'RIGHT' in me else 'c']=x; ys['t' if 'TOP' in me else 'b' if 'BOTTOM' in me else 'm']=y
        l=xs['l'] if 'l' in xs else xs['r']-w if 'r' in xs else xs['c']-w/2; r=xs['r'] if 'r' in xs and 'l' in xs else l+w
        t=ys['t'] if 't' in ys else ys['b']-h if 'b' in ys else ys['m']-h/2; b=ys['b'] if 'b' in ys and 't' in ys else t+h
        memo[k]=(l,t,r,b); return memo[k]
    ops=[]; order=[0]; LAY={'BACKGROUND':0,'BORDER':1,'ARTWORK':2,None:2,'OVERLAY':3}
    def tex(a): return picture(a,G)
    def walk(f,level,alpha,clip):
        if not rg(f,'__shown'): return
        kind=rg(f,'__kind'); al=rg(f,'__alpha'); alpha*=1 if al is None else al
        r=solve(f) if kind!='Line' else None; order[0]+=1
        if kind in('Texture','Line','FontString'):
            if rg(f,'__layer')=='HIGHLIGHT': return
            z=(level,LAY.get(rg(f,'__layer'),2),rg(f,'__sub') or 0,order[0]); tint=rg(f,'__tint'); o=dict(z=z,a=alpha,clip=clip,add=rg(f,'__blend')=='ADD',tint=list(tint.values()) if tint is not None else [1,1,1,1])
            if kind=='Line':
                a,b=rg(f,'__from'),rg(f,'__to'); s=scale(f); q=solve(a[1]); ops.append(dict(o,k='line',p=[q[0]+a[2]*s,q[1]-a[3]*s,q[0]+b[2]*s,q[1]-b[3]*s],w=rg(f,'__thick')*s,img=tex(rg(f,'__atlas')))); return
            if kind=='FontString':
                s=str(rg(f,'__text') or '')
                if s: ops.append(dict(o,k='text',r=r,s=s,px=fsize(f),col='#888888' if 'Disable' in (rg(f,'__font') or '') else '#ffd100' if 'Normal' in (rg(f,'__font') or '') else '#ffffff',right=rg(f,'__justify')=='RIGHT',sp=4 if rg(f,'__spacing') else 0))
                return
            g,c,a=rg(f,'__grad'),rg(f,'__color'),rg(f,'__atlas')
            if g is not None: ops.append(dict(o,k='grad',r=r,c=[list(v.values()) for v in g.values()]))
            elif a: co=rg(f,'__coord'); ops.append(dict(o,k='img',r=r,img=tex(a),co=list(co.values()) if co is not None else [0,1,0,1],turn=rg(f,'__turn') or 0,dull=rg(f,'__dull') or 0,round=rg(f,'__mask') is not None))
            elif c is not None: ops.append(dict(o,k='rect',r=r,c=list(c.values())))
            return
        if kind=='Mask': return
        lv=rg(f,'__level') or level+1
        if rg(f,'__clips'): clip=r
        tpl=rg(f,'__tpl')
        if tpl=='WowStyle1DropdownTemplate':
            lab=next((x[1] for x in f.Menu(f).values() if len(x)>1 and x[2] is True),''); base=dict(a=1,clip=None,add=False,tint=[1,1,1,1])
            ops.append(dict(base,z=(lv,0,0,0),k='rect',r=r,c=[.16,.14,.1,1])); ops.append(dict(base,z=(lv,1,0,0),k='text',r=(r[0]+9,r[1]+5,r[2],r[3]),s=lab,px=12,col='#ffd100',right=False,sp=0))
        if tpl=='PanelTabButtonTemplate': return
        for k in (rg(f,'__kids') or L.table()).values(): walk(k,lv,alpha,clip)
    fr=G.NS.ui.frame; walk(fr,fr.GetFrameLevel(fr),1,None)
    if rg(G.GameTooltip,'up') and TIP[0]:
        x,y=TIP[1]; base=dict(a=1,clip=None,add=False,tint=[1,1,1,1]); lines=[str(v) for v in G.GameTooltip.lines.values()]; w=max(measure(plain(l),12) for l in lines)+20
        ops.append(dict(base,z=(90,0,0,0),k='rect',r=(x-1,y-1,x+w+1,y+len(lines)*16+13),c=[.55,.43,.32,1])); ops.append(dict(base,z=(90,0,0,1),k='rect',r=(x,y,x+w,y+len(lines)*16+12),c=[.05,.05,.07,1]))
        for i,l in enumerate(lines): ops.append(dict(base,z=(91,0,0,i),k='text',r=(x+10,y+7+i*16,0,0),s=l,px=12,col='#ffffff',right=False,sp=0))
    ops.sort(key=lambda o:o['z']); return ops,solve(fr),[str(rg(t,'__text')) for t in fr.Tabs.values()]
from PIL import ImageFont
FT='/usr/share/fonts/opentype/inter/Inter-Medium.otf'; fonts={}
def measure(s,z): fonts.setdefault(z,ImageFont.truetype(FT,z)); return fonts[z].getlength(s)
JS=r"""
async ([ops,images,frame,tabs,on])=>{window.IM=window.IM||{};for(const k in images)if(!IM[k]){const i=new Image();i.src=images[k];await i.decode();IM[k]=i}
const v=document.querySelector('canvas'),g=v.getContext('2d');g.setTransform(2,0,0,2,0,0);g.fillStyle='#35502f';g.fillRect(0,0,980,660);const [L,T,R,B]=frame;g.fillStyle='#1b1712';g.fillRect(L,T,R-L,B-T);g.strokeStyle='#6b6253';g.lineWidth=2;g.strokeRect(L,T,R-L,B-T);g.fillStyle='#332b20';g.fillRect(L+1,T+1,R-L-2,20);g.font='500 12px Inter';g.textAlign='center';g.fillStyle='#ffd100';g.fillText('Player Journal',(L+R)/2,T+15);
const cache={},css=(t,a=1)=>`rgba(${t[0]*255},${t[1]*255},${t[2]*255},${a})`;
const tinted=(n,t,dull=0)=>{const q=t.slice(0,3).map(x=>Math.round(x*24)/24),k=n+q+Math.round(dull*20);if(cache[k])return cache[k];const i=IM[n],c=document.createElement('canvas');c.width=i.width;c.height=i.height;const h=c.getContext('2d');if(dull)h.filter=`grayscale(${dull})`;h.drawImage(i,0,0);h.filter='none';if(q.some(x=>x<1)){h.globalCompositeOperation='multiply';h.fillStyle=css(q);h.fillRect(0,0,c.width,c.height);h.globalCompositeOperation='destination-in';h.drawImage(i,0,0)}return cache[k]=c};
const text=o=>{const lines=o.s.split('\n');g.font=`500 ${o.px}px Inter`;g.textAlign='left';g.lineWidth=2.5;g.lineJoin='round';lines.forEach((l,n)=>{const parts=[];let col=o.col;l.replace(/\|c..([0-9a-f]{6})|\|r|\|A:([^:]+):(\d+):\d+\|a|\|T.*?\|t|[^|]+/g,(m,c,a,z)=>{if(c)col='#'+c;else if(m=='|r')col=o.col;else if(a)parts.push([a,+z]);else if(m[0]!='|')parts.push([m,0,col])});const w=parts.reduce((s,p)=>s+(p[1]||g.measureText(p[0]).width),0);let x=o.right?o.r[2]-w:o.r[0];const y=o.r[1]+o.px*.95+n*(o.px*1.2+o.sp);for(const p of parts){if(p[1]){if(IM[p[0]])g.drawImage(IM[p[0]],x,y-p[1]+3,p[1],p[1]);x+=p[1]}else{g.strokeStyle='rgba(0,0,0,.8)';g.strokeText(p[0],x,y);g.fillStyle=p[2];g.fillText(p[0],x,y);x+=g.measureText(p[0]).width}}})};
for(const o of ops){g.save();if(o.clip){g.beginPath();g.rect(o.clip[0],o.clip[1],o.clip[2]-o.clip[0],o.clip[3]-o.clip[1]);g.clip()}g.globalAlpha=Math.min(1,Math.max(0,o.a*o.tint[3]));if(o.add)g.globalCompositeOperation='lighter';const r=o.r;
if(o.k=='rect'){g.fillStyle=css(o.c,o.c[3]);g.fillRect(r[0],r[1],r[2]-r[0],r[3]-r[1])}
else if(o.k=='grad'){const q=g.createLinearGradient(r[0],0,r[2],0);q.addColorStop(0,css(o.c[0]));q.addColorStop(1,css(o.c[1]));g.fillStyle=q;g.fillRect(r[0],r[1],r[2]-r[0],r[3]-r[1])}
else if(o.k=='line'){const[a,b,c,d]=o.p,n=Math.hypot(c-a,d-b);g.translate(a,b);g.rotate(Math.atan2(d-b,c-a));g.drawImage(tinted(o.img,o.tint),0,-o.w/2,n,o.w)}
else if(o.k=='img'){const i=tinted(o.img,o.tint,o.dull),w=r[2]-r[0],h=r[3]-r[1];g.translate((r[0]+r[2])/2,(r[1]+r[3])/2);g.rotate(-o.turn);if(o.round){g.beginPath();g.arc(0,0,w/2*.92,0,7);g.clip()}const[a,b,c,d]=o.co;g.drawImage(i,a*i.width,c*i.height,(b-a)*i.width,(d-c)*i.height,-w/2,-h/2,w,h)}
else text(o);g.restore()}
let x=L+12;g.font='500 11px Inter';g.textAlign='center';tabs.forEach((t,i)=>{const w=g.measureText(t).width+34;g.fillStyle=i==on-1?'#3a2f1e':'#221c14';g.fillRect(x,B,w,24);g.strokeStyle='#6b6253';g.lineWidth=1;g.strokeRect(x,B,w,24);g.fillStyle=i==on-1?'#fff':'#ffd100';g.fillText(t,x+w/2,B+16);x+=w+3});
g.fillStyle='#c9a24a';g.beginPath();g.arc(L+26,T+24,32,0,7);g.fill();g.save();g.beginPath();g.arc(L+26,T+24,29,0,7);g.clip();g.drawImage(IM.corner,L-3,T-5,58,58);g.restore()}
"""
images['corner']=data(Image.open(D+'/corner.tga').convert('RGBA')); TIP=[False,(0,0)]
for c in ('mage','warrior','priest','rogue','hunter','paladin','druid','warlock'): picture('classicon-'+c,None)
SHOTS=[('1-early','party','Show(EventAt("run") - 2.5)'),('2-met','party','Show(EventAt("met") + 0.6)'),('3-dungeon','party','Show(EventAt("run") + 0.8)'),('4-killed','party','Show(EventAt("v") + 0.7)'),('5-ghost','party','Show(EventAt("v") + 2.9)'),('6-end','party','Show(NS.ui.journey.film.length, 6)'),
 ('7-raid','raid','Show(NS.ui.journey.film.length * 0.6)'),('8-raid-point','raid','Show(NS.ui.journey.film.length * 0.6) local p = NS.ui.journey for _, f in ipairs(W.frames) do if f.__scripts.OnMouseWheel then W.over = {[f] = true} end end for _, h in ipairs(p.here) do if h.id == RAIDER - 14 then W.cursor = {h.x, h.y} end end Play(0.1)')]
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/opt/pw-browsers/chromium'); page=b.new_page(viewport=dict(width=1960,height=1320)); page.set_content(f"<style>body{{margin:0}}</style><canvas width=1960 height=1320></canvas><i style='font-family:Inter'>x</i>")
    for name,scene,code in SHOTS:
        if only and name[0] not in only: continue
        L,G=load(scene); L.execute(code); TIP[0]='point' in name
        if TIP[0]: TIP[1]=(20+16+G.W.cursor[1]+14,30+33+G.W.cursor[2]+10)
        ops,frame,tabs=export(L,G); page.evaluate(JS,[ops,images,frame,tabs,G.NS.ui.tab]); page.locator('canvas').screenshot(path=f'{OUT}/{name}.png'); print(name,len(ops))
    b.close()
