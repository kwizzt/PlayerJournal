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
