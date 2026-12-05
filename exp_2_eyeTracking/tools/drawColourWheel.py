# Reproduces the r0013 response wheel exactly as the experiment draws it:
# code/shared/labHueToSrgb.m (CIE L*a*b* -> sRGB, D65) at the session's
# L* = 65, C* = 36, with 180 segments of 2 deg, wheel radius = hexagon radius / 2.
import math, numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.io import loadmat

L, C = 65.0, 36.0
WHITE = (0.95047, 1.0, 1.08883)
M = np.array([[ 3.2404542, -1.5371385, -0.4985314],
              [-0.9692660,  1.8760108,  0.0415560],
              [ 0.0556434, -0.2040259,  1.0572252]])

def lab_hue_to_srgb(hue_deg):
    a, b = C*math.cos(math.radians(hue_deg)), C*math.sin(math.radians(hue_deg))
    fy = (L + 16) / 116; fx = fy + a/500; fz = fy - b/200
    finv = lambda t: t**3 if t**3 > 0.008856 else (t - 16/116)/7.787
    xyz = np.array([finv(fx)*WHITE[0], finv(fy)*WHITE[1], finv(fz)*WHITE[2]])
    lin = np.clip(M @ xyz, 0, 1)
    srgb = np.where(lin <= 0.0031308, 12.92*lin, 1.055*lin**(1/2.4) - 0.055)
    return np.clip(srgb, 0, 1)

def px(c): return tuple(int(round(255*v)) for v in c)
def hexs(c): return '#%02X%02X%02X' % px(c)

# check against the colours actually saved for a participant
pool = loadmat('data_r0013/sbj_62/ChunkColorSetSampleTemp.mat', squeeze_me=True,
               struct_as_record=False)['ColorAssignment']
worst = max(float(np.abs(np.asarray(pool.ColorPool)[k] - lab_hue_to_srgb(float(np.asarray(pool.paletteHues)[k]))).max())
            for k in range(12))
print(f'max |difference| between recomputed and saved pool colours: {worst:.2g}')

GREY = px((0.6184,)*3)
W, H = 1700, 980
im = Image.new('RGB', (W, H), GREY); d = ImageDraw.Draw(im)
def font(sz):
    for p in ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
              '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf']:
        try: return ImageFont.truetype(p, sz)
        except OSError: pass
    return ImageFont.load_default()
f28, f20, f17 = font(28), font(20), font(17)

# ---- left: the response screen as drawn
cx, cy = 470, 580
Rhex = 285                      # hexagon radius (5.0 deg of visual angle on screen)
Rw   = Rhex / 2                 # colour wheel radius, = hexRadius/2 (2.5 deg)
ring = max(2, round(8 * Rhex / 202))   # 8 px line at the session's 202 px hexagon radius
hexpts = [(cx + Rhex*math.cos(math.radians(a)), cy - Rhex*math.sin(math.radians(a)))
          for a in range(90, 90 - 360, -60)]
d.line(hexpts + [hexpts[0]], fill=(0, 0, 0), width=3)
for i in range(180):                      # 180 segments, 2 deg each, as in the task
    a0 = i * 2
    col = px(lab_hue_to_srgb(a0))
    d.arc([cx-Rw, cy-Rw, cx+Rw, cy+Rw], -a0-2.2, -a0+0.2, fill=col, width=ring)
pointer = 35
item = round(75/2 * Rhex / 202)          # item disc, dotSizePix at that hexagon radius
d.pieslice([cx-item, cy-item, cx+item, cy+item], 0, 360, fill=px(lab_hue_to_srgb(pointer)))
tv = hexpts[0]                            # the probed vertex also shows the hovered colour
d.pieslice([tv[0]-item, tv[1]-item, tv[0]+item, tv[1]+item], 0, 360, fill=px(lab_hue_to_srgb(pointer)))
x1 = (cx + (Rw-6)*math.cos(math.radians(pointer)), cy - (Rw-6)*math.sin(math.radians(pointer)))
x2 = (cx + (Rw+20)*math.cos(math.radians(pointer)), cy - (Rw+20)*math.sin(math.radians(pointer)))
d.line([x1, x2], fill=(0, 0, 0), width=4)
d.text((cx, 140), 'Response screen as presented', font=f28, fill=(0,0,0), anchor='mm')
d.text((cx, 176), 'wheel radius = half the hexagon radius (2.5 deg),',
       font=f17, fill=(30,30,30), anchor='mm')
d.text((cx, 198), 'rotated by a random angle on every trial; the centre disc',
       font=f17, fill=(30,30,30), anchor='mm')
d.text((cx, 220), 'and the probed vertex preview the hue under the cursor',
       font=f17, fill=(30,30,30), anchor='mm')

# ---- right: the 12-colour pool
ox = 1130
d.text((ox, 140), 'The 12-colour pool (30 deg apart)', font=f28, fill=(0,0,0), anchor='mm')
d.text((ox, 176), 'the same circle sampled every 30 deg; six of these',
       font=f17, fill=(30,30,30), anchor='mm')
d.text((ox, 198), 'become the two learned chunks, six stay independent', font=f17, fill=(30,30,30), anchor='mm')
r, sw = 196, 42
for k in range(12):
    hue = k * 30
    ang = math.radians(hue)
    x, y = ox + r*math.cos(ang), 545 - r*math.sin(ang)
    d.ellipse([x-sw, y-sw, x+sw, y+sw], fill=px(lab_hue_to_srgb(hue)))
    lx, ly = ox + (r+86)*math.cos(ang), 545 - (r+86)*math.sin(ang)
    d.text((lx, ly-11), f'{hue} deg', font=f20, fill=(0,0,0), anchor='mm')
    d.text((lx, ly+12), hexs(lab_hue_to_srgb(hue)), font=f17, fill=(40,40,40), anchor='mm')

d.text((W/2, 60), 'r0013 colour wheel: isoluminant CIE L*a*b* hue circle, L* = 65, C* = 36',
       font=font(34), fill=(0,0,0), anchor='mm')
d.text((W/2, 100), 'every hue has the same CIE lightness, so display luminance cannot explain colour effects '
       '(background grey sRGB 0.618)', font=f20, fill=(30,30,30), anchor='mm')
d.text((W/2, H-40), 'generated from code/shared/labHueToSrgb.m and stimuli/ChunkColorSet_isoluminant.mat',
       font=f17, fill=(60,60,60), anchor='mm')

out = 'stimuli/colour_wheel_r0013.png'
im.save(out); print('wrote', out, im.size)
print('hex codes, hue 0-330:', ', '.join(hexs(lab_hue_to_srgb(k*30)) for k in range(12)))
