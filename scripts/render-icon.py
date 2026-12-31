# Render from the project root with Pillow and resvg-py. Keep launcher layers unmasked.
from pathlib import Path
from PIL import Image, ImageDraw
from io import BytesIO
import resvg_py
root=Path(__file__).resolve().parents[1]
media=root/'AppScope/resources/base/media'
svg=(root/'design/folio.svg').read_text(encoding='utf8')
def render(s):return Image.open(BytesIO(resvg_py.svg_to_bytes(svg_string=s))).convert('RGBA')
bg=render(svg.split('<g id="foreground"')[0]+'</svg>')
fg=render(svg.replace('<rect id="background"','<rect opacity="0" id="background"'))
icon=Image.alpha_composite(bg,fg)
# Standalone listing artwork, separate from the launcher layers.
icon.convert('RGB').save(root/'design/MangaTide-icon.png', optimize=True)
rounded=icon.copy()
mask_hd=Image.new('L',(4096,4096))
ImageDraw.Draw(mask_hd).rounded_rectangle((0,0,4095,4095),960,255)
rounded.putalpha(mask_hd.resize(icon.size,Image.Resampling.LANCZOS))
rounded.save(root/'design/MangaTide-icon-rounded.png', optimize=True)
splash=icon.copy()
mask=Image.new('L',(1024,1024));ImageDraw.Draw(mask).rounded_rectangle((0,0,1023,1023),240,255)
splash.putalpha(mask)
for img,name in ((bg.convert('RGB'),'folio_base'),(fg,'folio_mark'),(splash,'app_icon')):img.save(media/(name+'.png'),optimize=True)
preview=Image.new('RGB',(500,280),'#eef1f6')
for x,y,d in ((24,20,240),(304,46,112),(308,185,56),(392,193,40)):
 m=Image.new('L',(1024,1024));ImageDraw.Draw(m).rounded_rectangle((0,0,1023,1023),240 if d in (240,56) else 512,255)
 preview.paste(icon.resize((d,d),Image.Resampling.LANCZOS),(x,y),m.resize((d,d),Image.Resampling.LANCZOS))
preview.save(root/'design/icon-preview.png')
