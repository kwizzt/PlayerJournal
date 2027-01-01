"""Turns the logo into the addon's two textures: python3 textures.py LOGO_DIR ADDON_DIR"""
import sys
from PIL import Image, ImageDraw, ImageFilter
L,O=sys.argv[1:3]
Image.open(L+'/player-journal-logo.png').convert('RGB').resize((64,64),Image.LANCZOS).convert('RGBA').save(O+'/logo.tga') # uncompressed, 32-bit
# window corner: round, so the picture is a little smaller, with the edge of its own background carried on around it
art=Image.open(L+'/player-journal-logo-no-frame.png').convert('RGB'); N=512; k=464
c=art.resize((N,N),Image.LANCZOS)
patch=art.crop((0,200,40,400)).resize((102,512)); back=Image.new('RGB',(N,N))
for x in range(0,N,102): back.paste(patch if x//102%2 else patch.transpose(Image.FLIP_LEFT_RIGHT),(x,0))
m=Image.new('L',(k,k),0); ImageDraw.Draw(m).rectangle((10,10,k-11,k-11),fill=255); m=m.filter(ImageFilter.GaussianBlur(5))
back.paste(art.resize((k,k),Image.LANCZOS),((N-k)//2,(N-k)//2),m)
a=Image.new('L',(N,N),0); ImageDraw.Draw(a).ellipse((2,2,N-3,N-3),fill=255)
back=back.convert('RGBA'); back.putalpha(a); back.resize((128,128),Image.LANCZOS).save(O+'/corner.tga')
# the Ganker and label marks, in their own colors
def mark(name,color,shapes):
    m=Image.new('L',(256,256),0); d=ImageDraw.Draw(m)
    for fill,points in shapes: d.polygon([(x*256/24,y*256/24) for x,y in points],fill=fill)
    if name=='label': d.ellipse((53,64,96,107),fill=0)
    i=Image.new('RGBA',(256,256),color+(0,)); i.putalpha(m); i.resize((32,32),Image.LANCZOS).save(O+f'/{name}.tga')
mark('ganker',(217,160,255),[(255,[(12,23),(8.8,18),(8.8,8.5),(15.2,8.5),(15.2,18)]),(255,[(5,5.5),(19,5.5),(19,8.5),(5,8.5)]),(255,[(10.2,1),(13.8,1),(13.8,5.5),(10.2,5.5)])])
mark('label',(240,220,174),[(255,[(2,3),(11.5,3),(22,13.5),(13.5,22),(2,11.5)])])
# the sparkle of buffs that were answered: four points with hollow sides
import math
def sparkle():
    m=Image.new('L',(256,256),0); p=[]
    for q in range(4):
        for i in range(24): # a quarter of an astroid
            t=(q+i/24)*math.pi/2; p.append((128+118*math.copysign(abs(math.cos(t))**3,math.cos(t)),128+118*math.copysign(abs(math.sin(t))**3,math.sin(t))))
    ImageDraw.Draw(m).polygon(p,fill=255); m=m.filter(ImageFilter.MaxFilter(9))
    i=Image.new('RGBA',(256,256),(159,240,176,0)); i.putalpha(m); i.resize((32,32),Image.LANCZOS).save(O+'/sparkle.tga')
sparkle()
# the round ends of the pill with buff counts, 9 by 18 on screen with an edge of 1; the colors are those of Look.CountPill
def end(name,fill,left):
    k=32; i=Image.new('RGBA',(18*k,18*k),(201,162,74,0)); d=ImageDraw.Draw(i)
    d.ellipse((0,0,18*k-1,18*k-1),fill=(201,162,74,255)); d.ellipse((k,k,17*k-1,17*k-1),fill=fill+(255,))
    i.crop((0,0,9*k,18*k) if left else (9*k,0,18*k,18*k)).resize((32,64),Image.LANCZOS).save(O+f'/{name}.tga')
end('pillleft',(20,56,33),True); end('pillright',(74,20,18),False)
# the button for asking a mage, 34 by 34 on screen: a gold ring with what it asks for, or a check once it is sent
def ask(name,left,right,icons):
    k=8; n=34*k; i=Image.new('RGBA',(n,n),(201,162,74,0)); d=ImageDraw.Draw(i)
    d.ellipse((0,0,n-1,n-1),fill=(201,162,74,255)); inner=Image.new('RGBA',(n,n),right+(255,)); inner.paste(left+(255,),(0,0,n//2,n))
    m=Image.new('L',(n,n),0); ImageDraw.Draw(m).ellipse((3*k,3*k,31*k-1,31*k-1),fill=255); i.paste(inner,(0,0),m)
    for icon,size,x in icons:
        p=Image.open(O+f'/{icon}.tga').convert('RGBA').resize((size*k,size*k),Image.LANCZOS); i.alpha_composite(p,(int(x*k),int((17-size/2)*k)))
    if not icons: d.line([(11*k,17.5*k),(15*k,22*k),(23*k,12*k)],fill=(159,240,176,255),width=3*k,joint='curve')
    i.resize((64,64),Image.LANCZOS).save(O+f'/ask{name}.tga')
W,F,OK=(18,48,80),(74,50,18),(20,56,33)
ask('water',W,W,[('water',20,7)]); ask('food',F,F,[('food',20,7)]); ask('both',W,F,[('water',14,3.5),('food',14,16.5)]); ask('done',OK,OK,[])
# the clock for when you last saw someone and the flag for when you first met, 14 by 14 on screen
def drawn(name,draw):
    i=Image.new('RGBA',(256,256),(0,0,0,0)); draw(ImageDraw.Draw(i)); i.resize((32,32),Image.LANCZOS).save(O+f'/{name}.tga')
def clock(d):
    d.ellipse((10,10,246,246),fill=(232,196,104,255)); d.ellipse((38,38,218,218),fill=(38,31,20,255))
    for p in ((128,68),(178,152)): d.line([(128,128),p],fill=(255,240,200,255),width=24); d.ellipse((p[0]-12,p[1]-12,p[0]+12,p[1]+12),fill=(255,240,200,255))
    d.ellipse((114,114,142,142),fill=(255,240,200,255))
def flag(d):
    d.polygon([(66,24),(236,82),(66,146)],fill=(79,200,110,255)); d.rounded_rectangle((40,10,68,248),14,fill=(222,200,150,255))
drawn('clock',clock); drawn('flag',flag)
