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
