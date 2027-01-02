"""Draws the addon's window as the simulated game laid it out: python3 draw.py OUTDIR [NUMBERS]
With JOURNAL=empty, day or year in the environment: every page of a journal of that size, or those named;
with WORDS=off too: without what people say."""
import lupa.lua51 as lupa, os, sys, re, html, subprocess, functools
from PIL import ImageFont
T=os.path.dirname(os.path.abspath(__file__)); D=os.path.dirname(T); OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
files=[l.strip() for l in open(D+'/PlayerJournal.toc') if l.strip().endswith('.lua')]
L=lupa.LuaRuntime(unpack_returned_tuples=True); L.execute(open(T+'/mock.lua').read()); G=L.globals()
G.FILES=L.table(*files); G.SRC=L.table(*[open(D+'/'+f).read() for f in files])
rg=L.eval('function(t,k) return rawget(t,k) end')
FONT='/usr/share/fonts/opentype/inter/Inter-Medium.otf'
SIZE={'GameFontNormalHuge':20,'GameFontHighlightLarge':16,'GameFontNormalLarge':16,'GameFontHighlight':12,'GameFontNormal':12,'GameFontDisable':12}
SMALL={'small':10}
font=functools.lru_cache(None)(lambda s:ImageFont.truetype(FONT,s))
def size(f):
    o=rg(f,'__fontobj')
    if o is not None and not isinstance(o,str): return o.size
    if rg(f,'__size'): return rg(f,'__size')
    return SIZE.get(rg(f,'__font'),10 if 'Small' in (rg(f,'__font') or '') else 12)
TOK=re.compile(r'\|c([0-9a-f]{8})|\|cn(\w+):|\|r|\|A:([^:]+):(\d+):\d+\|a|\|T([^:]+):(\d+)(?::(\d+))?\|t|\|H.*?\|h|\|h',re.I)
def parts(s):
    col=None; i=0
    for m in TOK.finditer(s):
        if m.start()>i: yield 't',s[i:m.start()],col
        i=m.end()
        if m[1]: col='#'+m[1][2:]
        elif m[2]: col='#0070dd'
        elif m[0]=='|r': col=None
        elif m[3]: yield 'i',m[3],int(m[4])
        elif m[5]: yield 'i',m[5],int(m[7] or m[6])
    if i<len(s): yield 't',s[i:],col
def width(s,z): return max(sum(font(z).getlength(p[1]) if p[0]=='t' else p[2] for p in parts(l)) for l in s.split('\n'))
def height(f,w):
    s=str(rg(f,'__text') or ''); z=size(f); sp=4 if rg(f,'__spacing') else 0; n=0
    for l in s.split('\n'):
        n+=1; x=0
        if w and rg(f,'__wrap') is not False:
            for word in re.findall(r'\S+\s*',re.sub(TOK,'',l)):
                a=font(z).getlength(word)
                if x and x+font(z).getlength(word.rstrip())>w: n+=1; x=0
                x+=a
    tall=max([int(m[4] or m[6]) for m in TOK.finditer(s) if m[4] or m[6]]+[z]) if rg(f,'__fontobj') is not None else z # icons make a tooltip row higher (seen in the game)
    return n*z+(n-1)*sp+tall-z
G.MEASURE_W=lambda f:width(str(rg(f,'__text')),size(f)); G.MEASURE_H=lambda f:height(f,rg(f,'__w'))
L.execute('''local mt = getmetatable(UIParent) local M = mt.__index GetM = M''')
L.execute('''local old = CreateFrame local probe = CreateFrame("Frame") local idx = getmetatable(probe).__index
getmetatable(probe).__index = function(t, k) if k == "GetStringWidth" then return function(s) return MEASURE_W(s) end elseif k == "GetStringHeight" then return function(s) return MEASURE_H(s) end elseif k == "SetSpacing" then return function(s) s.__spacing = true end elseif k == "SetTexCoord" then return function(s, _, _, a) s.__flip = a == 1 end elseif k == "SetDesaturated" then return function(s, b) s.__gray = b end elseif k == "SetAlpha" then return function(s, a) s.__alpha = a end end return idx(t, k) end''')
JOURNAL=os.environ.get('JOURNAL'); G.JOURNAL=JOURNAL; G.QUIET=os.environ.get('WORDS')=='off'
L.execute(open(T+('/journals.lua' if JOURNAL else '/scene.lua')).read())
ui=lambda:G.NS.ui
key=L.eval('function(t) return tostring(t) end')
def solve(f,memo):
    k=key(f)
    if k in memo: return memo[k]
    memo[k]=(0,0,0,0)
    a=rg(f,'__all')
    if a is not None: r=solve(a,memo); memo[k]=r; return r
    if k==key(G.UIParent): r=(0,0,980,660); memo[k]=r; return r
    w,h=rg(f,'__w'),rg(f,'__h'); xs,ys={},{}; pts=rg(f,'__points'); par=rg(f,'__parent')
    if pts is None:
        r=solve(par,memo) if par is not None else (0,0,0,0); memo[k]=r; return r
    for _,p in pts.items():
        q=solve(p[2],memo) if p[2] is not None else (0,0,980,660); rp=p[3]
        x=q[0] if 'LEFT' in rp else q[2] if 'RIGHT' in rp else (q[0]+q[2])/2
        y=q[1] if 'TOP' in rp else q[3] if 'BOTTOM' in rp else (q[1]+q[3])/2
        x+=p[4]; y-=p[5]; me=p[1]
        xs['l' if 'LEFT' in me else 'r' if 'RIGHT' in me else 'c']=x; ys['t' if 'TOP' in me else 'b' if 'BOTTOM' in me else 'm']=y
    kind=rg(f,'__kind')
    if kind=='FontString':
        s=str(rg(f,'__text') or '')
        ww=xs['r']-xs['l'] if 'l' in xs and 'r' in xs else w
        if w is None: w=ww if ww is not None else width(s,size(f))
        h=height(f,ww)
    if w is None: w=0
    if h is None: h=25 if rg(f,'__tpl')=='WowStyle1DropdownTemplate' else 0
    l=xs['l'] if 'l' in xs else xs['r']-w if 'r' in xs else xs['c']-w/2
    r=xs['r'] if 'r' in xs else l+w
    t=ys['t'] if 't' in ys else ys['b']-h if 'b' in ys else ys['m']-h/2
    b=ys['b'] if 'b' in ys else t+h
    if 'm' in ys and ('t' in ys) != ('b' in ys): # a corner and a middle stretch it, and texts sit in the middle; top and bottom together win (seen in the game)
        print('STRETCHED',s[:40] if kind=='FontString' else kind); half=abs(ys['m']-(t if 't' in ys else b)); t,b=ys['m']-half,ys['m']+half
    memo[k]=(l,t,r,b); return memo[k]
ICON={'favorite-off':('☆','#8a8a8a'),'ganker':('†','#d9a0ff'),'label':('◆','#f0dcae'),'UI-CheckBox-Check':('✓','#ffd100'),'AlertNew':('▲','#ffb84d'),'fav':('★','#ffd100'),'friend':('☻','#4fe08a'),'RaidTargetingIcon_8':('☠','#fff'),'pin':('⚑','#ffd100'),'Alliance':('♞','#8ab8ff'),'Horde':('♜','#ff6a5a'),'sortarrow':('▼','#ffd100'),'setting':('⚙','#d9c48a'),'Question':('?','#ccc')}
CLASS={'mage':'#3fc7eb','warrior':'#c69b6d','priest':'#ddd','rogue':'#d8cf50','hunter':'#aad372','paladin':'#f48cba','druid':'#ff7c0a','warlock':'#8788ee','shaman':'#0070dd'}
def icon(a,s,flip=False,gray=False,inline=False):
    m=re.match('classicon-(.*)',a)
    if m: ch,c,bg=m[1][0].upper(),'#111',CLASS[m[1]]
    else:
        ch,c=next((v for k,v in ICON.items() if k.lower() in a.lower()),('▪','#fff')); bg='none'
        if 'favorite' in a: ch,c='★','#ffd100'
        if 'mappin' in a: ch,c='⚑','#86eadb'
        if 'icon-friend' in a: ch,c='☻','#4fe08a'
    own=re.search(r'PlayerJournal\\(\w+\.tga)',a)
    if own: return f"<img src='{picture(own[1])}' style='width:{s}px;height:{s}px;vertical-align:middle'>"
    if 'spacer' in a: return f"<span style='display:inline-block;width:{s}px'></span>"
    if gray: c='#777'
    st=f"font:bold {s*0.8:.0f}px/{s:.0f}px sans-serif;width:{s:.0f}px;height:{s:.0f}px;text-align:center;color:{c};background:{bg};"
    if flip: st+='transform:scaleY(-1);'
    return f"<span style='display:inline-block;vertical-align:middle;overflow:hidden;{st}'>{ch}</span>"
import base64, io, shutil
CHROME=shutil.which('google-chrome') or '/opt/pw-browsers/chromium'
from PIL import Image
@functools.lru_cache(None)
def picture(name):
    b=io.BytesIO(); Image.open(D+'/'+name).convert('RGBA').save(b,'PNG'); return 'data:image/png;base64,'+base64.b64encode(b.getvalue()).decode()
CORNER=picture('corner.tga')
LAY={'BACKGROUND':0,'BORDER':1,'ARTWORK':2,None:2,'OVERLAY':3,'HIGHLIGHT':9}
def draw(n):
    own=G.Scene(n); memo={}; out=[]; box={}; late=[]
    def put(r,st,inner='',clip=None):
        if r[2]<=r[0] or r[3]<=r[1]: 
            if not inner: return
        x0,y0,x1,y1=r
        c=''
        if clip: 
            c=f"clip-path:inset({max(0,clip[1]-y0):.1f}px {max(0,x1-clip[2]):.1f}px {max(0,y1-clip[3]):.1f}px {max(0,clip[0]-x0):.1f}px);"
        out.append(f"<div style='position:absolute;left:{x0:.1f}px;top:{y0:.1f}px;width:{x1-x0:.1f}px;height:{y1-y0:.1f}px;{st}{c}'>{inner}</div>")
    def walk(f,clip):
        if not rg(f,'__shown'): return
        kind,tpl=rg(f,'__kind'),rg(f,'__tpl'); r=solve(f,memo)
        if kind=='Texture':
            if rg(f,'__layer')=='HIGHLIGHT': return
            a=rg(f,'__atlas'); c=rg(f,'__color')
            own=re.search(r'PlayerJournal\\(\w+\.tga)',a) if a else None
            if own: put(r,f'background:url({picture(own[1])}) 0 0/100% 100%;','',clip)
            elif a: put(r,'',icon(a,r[3]-r[1],rg(f,'__flip'),rg(f,'__gray')),clip)
            elif rg(f,'__grad'): a,b=rg(f,'__grad').values(); q=lambda c:','.join(f'{v*255:.0f}' for v in list(c.values())[:3])+f',{c[4]}'; put(r,f'background:linear-gradient(90deg,rgba({q(a)}),rgba({q(b)}));','',clip)
            elif c: put(r,f"background:rgba({c[1]*255:.0f},{c[2]*255:.0f},{c[3]*255:.0f},{c[4]});",'',clip)
            return
        if kind=='FontString':
            if rg(f,'__alpha')==0: return
            s=str(rg(f,'__text') or ''); z=size(f); fn=rg(f,'__font') or ''
            rgb=rg(f,'__rgb'); base='rgb('+','.join(f'{v*255:.0f}' for v in rgb.values())+')' if rgb is not None else '#888' if 'Disable' in fn else '#ffd100' if 'Normal' in fn else '#fff'
            t=''.join(f"<span style='color:{p[2] or base}'>{html.escape(p[1])}</span>" if p[0]=='t' else icon(p[1],p[2],inline=True) for p in parts(s)).replace('\n','<br>')
            wrap=rg(f,'__wrap') is not False
            nat=width(s,z); fixed=r[2]-r[0]
            ws='pre-wrap' if wrap and nat>fixed+1 else 'pre'
            j=rg(f,'__justify'); just=(j or ('center' if fixed-nat<1 and rg(f,'__fontobj') is None else 'left')).lower()
            lh=z+(4 if rg(f,'__spacing') else 0)
            put((r[0],r[1],r[2]+1,r[3]+4),f"opacity:{1 if rg(f,'__alpha') is None else rg(f,'__alpha')};font:500 {z}px/{lh}px Inter;color:{base};text-align:{just};white-space:{ws};overflow:hidden;text-overflow:ellipsis;text-shadow:1px 1px 1px #000;",t,clip); return
        if kind=='GameTooltip': put(r,'background:#111;border:2px solid #8d6e52;border-radius:4px;box-sizing:border-box;')
        if tpl=='PortraitFrameTemplate': put(r,'background:#1b1712;border:2px solid #6b6253;box-sizing:border-box;'); put((r[0],r[1],r[2],r[1]+22),'background:#332b20;color:#ffd100;font:500 12px/22px Inter;text-align:center;','Player Journal')
        if tpl=='PortraitFrameTemplate': late.append(lambda: (put((r[0]-5,r[1]-7,r[0]+57,r[1]+55),f'background:url({CORNER}) center/100%;border:3px solid #c9a24a;border-radius:50%;box-sizing:border-box;'), put((r[2]-23,r[1]+1,r[2]-3,r[1]+21),'background:#7a1510;border:1px solid #c9a24a;border-radius:3px;box-sizing:border-box;color:#ffd100;font:bold 12px/18px sans-serif;text-align:center;','✕')))
        if tpl=='SearchBoxTemplate' : put(r,'background:#0b0a08;border:1px solid #6b6253;box-sizing:border-box;color:#888;font:500 10px/20px Inter;padding-left:20px;overflow:hidden;white-space:nowrap;',html.escape(str(rg(f,'__text') or rg(rg(f,'Instructions'),'__text'))))
        if tpl=='WowStyle1DropdownTemplate':
            ms=f.Menu(f); lab='Options' if ms[1][1].startswith('Save') else next((x[1] for x in ms.values() if len(x)>1 and x[2] is True),'')
            put(r,'background:#2a241b;border:1px solid #7a6a45;box-sizing:border-box;color:#ffd100;font:500 11px/23px Inter;padding-left:8px;overflow:hidden;white-space:nowrap;',html.escape(lab)+'<span style="position:absolute;right:6px">▾</span>')
        if tpl=='UICheckButtonTemplate': # the game's box has a wide empty edge
            off=rg(f,'__off'); put((r[0]+5,r[1]+5,r[2]-5,r[3]-5),f"background:#0b0a08;border:1px solid {'#4a453a' if off else '#9a8a65'};border-radius:2px;box-sizing:border-box;color:{'#777' if off else '#ffd100'};font:bold 15px/14px DejaVu Sans,sans-serif;text-align:center;",'✓' if rg(f,'__checked') else '')
        if tpl=='UIRadioButtonTemplate': put((r[0]+1,r[1]+1,r[2]-1,r[3]-1),'background:'+('radial-gradient(circle,#ffd100 34%,#0b0a08 42%)' if rg(f,'__checked') else '#0b0a08')+';border:1px solid #9a8a65;border-radius:50%;box-sizing:border-box;')
        if tpl=='UIPanelButtonTemplate': put(r,'background:#6d1410;border:1px solid #a33;box-sizing:border-box;color:#ffd100;font:500 11px/19px Inter;text-align:center;',str(rg(f,'__text')))
        if tpl=='InputBoxTemplate': put((r[0]-5,r[1],r[2],r[3]),'background:#0b0a08;border:1px solid #6b6253;box-sizing:border-box;color:#fff;font:500 12px/20px Inter;padding-left:6px;white-space:nowrap;overflow:hidden;',html.escape(str(rg(f,'__text') or '')))
        if tpl=='InputScrollFrameTemplate':
            put((r[0]-5,r[1]-5,r[2]+5,r[3]+5),'background:#0b0a08;border:1px solid #6b6253;box-sizing:border-box;')
            put(r,'color:#fff;font:500 12px/14px Inter;white-space:pre-wrap;overflow:hidden;',html.escape(str(f.EditBox.GetText(f.EditBox))) or '<span style="color:#888">'+str(rg(rg(f.EditBox,'Instructions'),'__text'))+'</span>')
            if rg(f,'more') is not None and rg(rg(f,'more'),'__shown') is not False: walk(rg(f,'more'),clip)
            return
        if kind=='EventFrame': put((r[0],r[1],r[0]+8,r[3]),'background:#3a3226;'); return
        kids=list((rg(f,'__kids') or L.table()).values())
        rows=rg(f,'__rows')
        if rows is not None:
            clip=r; put(r,'background:rgba(0,0,0,.25);'); y=r[1]; hs=rg(f,'__heights')
            for i,row in rows.items():
                memo[key(row)]=(r[0],y,r[2],y+hs[i]); y+=hs[i]
                if y-hs[i]<r[3]: walk(row,clip)
            return
        for t in sorted([k for k in kids if rg(k,'__kind') in('Texture','FontString')],key=lambda k:LAY.get(rg(k,'__layer'),2)): walk(t,clip)
        for k in kids:
            if rg(k,'__kind') not in('Texture','FontString') and rg(k,'__tpl')!='PanelTabButtonTemplate': walk(k,clip)
    walk(own if own is not None else ui().frame if JOURNAL else G.NS.warning if n==8 else G.NS.recap if n==14 else G.GameTooltip if 17<n<22 or n in (29,48,49,50) else G.PICTURE if n in (24,25,26,30,31,34,35,36,37,38,39,40,41,42,45,56) else ui().frame,None)
    for f in late: f()
    if own is None and ui() and ui().frame and rg(ui().frame,'__shown') and n not in (8,14,18,19,20,21,24,25,26,29,30,31,34,35,36,37,38,39,40,41,42,45,56,48,49,50):
        fr=solve(ui().frame,memo); x=fr[0]+12
        for i,tab in enumerate(ui().frame.Tabs.values(),1):
            nm=str(rg(tab,'__text')); on=ui().tab==i and not rg(ui().options,'__shown'); w=font(11).getlength(nm)+34
            put((x,fr[3]-1,x+w,fr[3]+24),f"background:{'#3a2f1e' if on else '#221c14'};border:1px solid #6b6253;border-top:{'none' if on else '1px solid #6b6253'};border-radius:0 0 5px 5px;box-sizing:border-box;color:{'#fff' if on else '#ffd100'};font:500 11px/24px Inter;text-align:center;",nm); x+=w+3
    if G.MENU: # an open menu, as high as the game would make it
        m=solve(G.MENU,memo); items=[v for k,v in G.MENU.Menu(G.MENU).items() if isinstance(k,int)]; w=max(font(11).getlength(i[1]) for i in items)+44; x=min(m[0],975-w); y=m[3]+2; room=min(400,655-y); inner=''
        for i in items:
            inner+=f"<div style='height:20px;white-space:nowrap;color:{'#ffd100' if len(i)<2 else '#fff'}'>{'' if len(i)<2 else '<span style=color:#ffd100>'+(('☑' if i[2] else '☐') if rg(G.MENU,'__tpl')=='UIPanelIconDropdownButtonTemplate' else '◉' if i[2] else '○')+'</span> '}{html.escape(i[1])}</div>"
        out.append(f"<div style='position:absolute;left:{x}px;top:{y}px;width:{w}px;max-height:{room}px;overflow:hidden;background:#14110d;border:1px solid #7a6a45;padding:6px 8px;box-sizing:border-box;font:500 11px/20px Inter'>{inner}</div>")
    if G.TIP:
        a=solve(G.TIP[1],memo); inner=''.join('<div style="min-height:6px">'+''.join(f"<span style='color:{p[2] or 'inherit'}'>{html.escape(p[1]).replace(chr(10),'<br>')}</span>" if p[0]=='t' else icon(p[1],p[2],inline=True) for p in parts(str(l)))+'</div>' for l in G.TIP[2].values())
        out.append(f"<div style='position:absolute;left:{min(a[0],660)}px;bottom:{660-a[1]+2}px;max-width:300px;background:#0a0a0f;border:1px solid #8d8d9d;border-radius:4px;padding:8px 10px;font:500 12px/15px Inter;color:#fff'>{inner}</div>")
    p=f'{OUT}/{n}.html'; open(p,'w').write("<meta charset=utf8><style>@font-face{font-family:Inter;src:url(file://"+FONT+")}body{margin:0;background:#35502f}</style>"+''.join(out))
    subprocess.run([CHROME,'--headless','--no-sandbox','--disable-gpu','--hide-scrollbars','--allow-file-access-from-files',f'--screenshot={OUT}/{n}.png','--window-size=980,660','--force-device-scale-factor=2','file://'+os.path.abspath(p)],capture_output=True,timeout=60)
for n in (sys.argv[2:] or G.PAGES[JOURNAL].split()) if JOURNAL else map(int,sys.argv[2:] or [*range(1,22),32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,*range(48,57)]): draw(n)
