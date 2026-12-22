from PIL import Image, ImageDraw, ImageFont
import os, sys
out = sys.argv[1]
sizes = {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}
def font(size):
    p='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    return ImageFont.truetype(p, size) if os.path.exists(p) else ImageFont.load_default()
for name, s in sizes.items():
    img = Image.new('RGBA', (s, s), (0,0,0,0))
    d = ImageDraw.Draw(img)
    for y in range(s):
        t = y / max(1, s-1)
        d.line([(0,y),(s,y)], fill=(int(11+10*t), int(42+59*t), int(91+125*t), 255))
    mask = Image.new('L', (s,s), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0,0,s-1,s-1], radius=int(s*0.22), fill=255)
    img.putalpha(mask)
    d = ImageDraw.Draw(img)
    cx, cy = s//2, int(s*0.38); w, h = int(s*0.36), int(s*0.16)
    d.polygon([(cx-w,cy),(cx,cy-h),(cx+w,cy),(cx,cy+h)], fill=(0,180,216,255))
    d.rectangle([cx-int(w*0.55), cy+int(h*0.5), cx+int(w*0.55), cy+int(h*1.5)], fill=(255,255,255,255))
    d.line([(cx+w,cy),(cx+w,cy+int(s*0.18))], fill=(255,209,102,255), width=max(2,int(s*0.03)))
    d.text((cx, int(s*0.80)), 'H', font=font(int(s*0.30)), fill=(255,255,255,255), anchor='mm')
    dd = os.path.join(out, f'mipmap-{name}'); os.makedirs(dd, exist_ok=True)
    img.save(os.path.join(dd, 'ic_launcher.png'))
print('icons written')
