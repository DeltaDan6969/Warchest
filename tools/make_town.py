"""Makes the village's 16 surface pictures and their bump maps (all repeat without seams), and packs the plants.
Run from the project folder: python3 tools/make_town.py [folder with BabylonJS/Assets meshes/Trees]"""
import sys
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
N = 512
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:N, 0:N] / N

def noise(size, stretch=(1, 1), power=1.6):
    """Repeating noise, 0 to 1. size: how many lumps across."""
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy, fx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing='ij')
    r = np.hypot(fx * stretch[0], fy * stretch[1])
    keep = 1 / np.maximum(r, size) ** power * (r > 0) * np.exp(-(r / 230) ** 4)
    out = np.real(np.fft.ifft2(f * keep))
    out = (out - out.mean()) / out.std()
    return np.clip(out * 0.2 + 0.5, 0, 1)

def cells(count, squash=1.0, jitter=0.9):
    """Repeating stones: distance to the gap between them, and a number for each stone."""
    n = int(round(count ** 0.5))
    p = np.array([((i + 0.5 + (k % 2) * 0.5 + jitter * (rng.random() - 0.5)) / n % 1, (k + 0.5 + jitter * (rng.random() - 0.5)) / n) for k in range(n) for i in range(n)])
    first = np.full((N, N), 9.0); second = first.copy(); who = np.zeros((N, N), int)
    for i, (px, py) in enumerate(p):
        dx = np.abs(xx - px); dx = np.minimum(dx, 1 - dx)
        dy = np.abs(yy - py); dy = np.minimum(dy, 1 - dy)
        d = np.hypot(dx, dy * squash)
        near = d < first
        second = np.where(near, first, np.minimum(second, d)); who = np.where(near, i, who); first = np.where(near, d, first)
    return (second - first) * n, who, len(p)

def rows(high, wide, gap, shift=0.5):
    """Bricks, tiles or boards: distance in from the edge, and a number for each."""
    r = np.floor(yy * high).astype(int)
    x = (xx * wide + (r % 2) * shift) % wide
    k = np.floor(x).astype(int)
    fx, fy = x % 1, (yy * high) % 1
    edge = np.minimum(np.minimum(fx, 1 - fx) / wide, np.minimum(fy, 1 - fy) / high)
    return np.clip(edge / gap, 0, 1), r * wide + k, high * wide, fx, fy

def tint(who, count, amount, hue=0.04):
    v = 1 + (rng.random(count) - 0.5) * amount
    h = 1 + (rng.random((count, 1)) - 0.5) * hue * np.array([[1.2, 0.1, -1.2]])      # warmer or cooler, never green or purple
    return v[who][..., None] * h[who]

def grey(v):
    return np.repeat(v[..., None], 3, 2)
smooth = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
fine, mid, big = noise(60, power=.8), noise(14), noise(3)
out = []          # (colour around 0.5, height)

# 0 plaster: trowel marks, stains and a few cracks
crack, _, _ = cells(9, jitter=1.3)
crack = 1 - smooth(0.0, 0.018, crack + (mid - .5) * .10) * 1.0
crack *= smooth(.60, .74, noise(3))
h = fine * .3 + mid * .5 - crack * .3
out.append((grey(.5 * (.80 + big * .22 + mid * .10 + fine * .10) * (1 - crack * .22)), h))
# 1 brick
edge, who, n, fx, fy = rows(26, 8, .0045)
e = smooth(.2, 1, edge + (fine - .5) * .5)
c = grey(.50 * (.78 + fine * .30 + mid * .15)) * tint(who, n, .5, .16)
mortar = np.array([.66, .70, .72]) * (.75 + fine * .35)[..., None]
out.append((c * e[..., None] + mortar * (1 - e[..., None]), e * 1.0 + fine * .25))
# 2 roof tiles: overlapping rows, round-ended
high, wide = 8, 10
r = np.floor(yy * high).astype(int); x = (xx * wide + (r % 2) * .5) % wide; k = np.floor(x).astype(int); fx = x % 1; fy = (yy * high) % 1
arch = 1 - (np.abs(fx - .5) * 2) ** 2
side = smooth(0, .07, np.minimum(fx, 1 - fx))
lip = smooth(1.0, .93, fy)
lit = (.62 + .38 * smooth(0, .3, fy)) * (.7 + .3 * side)
out.append((grey(.56 * lit * (.8 + fine * .25 + mid * .2)) * tint(r * wide + k, high * wide, .45, .14), (fy * .7 + arch * .8) * side * lip + fine * .1))
# 3 planks (grain runs along x)
def boards(high, wide, gap, dark):
    edge, who, n, fx, fy = rows(high, wide, gap, .37)
    move = rng.random(n)[who]
    g = noise(5, (1, .09), 1.3)
    ys = ((yy * N + move * 300).astype(int) % N); xs = ((xx * N + move * 170).astype(int) % N)
    g = g[ys, xs]; line = np.abs(np.sin((g * 9 + fine * .3) * np.pi))
    e = smooth(.1, 1, edge)
    c = grey(.52 * (.66 + g * .42 + line * .18) * (1 - (1 - e) * dark)) * tint(who, n, .34, .06)
    return c, e * .8 + line * .16 + g * .15
out.append(boards(9, 1, .006, .8))
# 4 paint: brush marks, faint chips
brush = noise(8, (1, .08), 1.2)
chip = smooth(.86, .92, noise(16))
out.append((grey(.5 * (.88 + brush * .16 + fine * .08) * (1 - chip * .12)), brush * .5 - chip * .2))
# 5 road: tarmac with grit, patches and cracks
grit = rng.random((N, N)); grit = np.asarray(Image.fromarray((np.tile(grit, (3, 3)) * 255).astype('u1')).filter(ImageFilter.GaussianBlur(.8)).crop((N, N, 2 * N, 2 * N))) / 255.
grit = np.clip((grit - .5) * 3 + .5, 0, 1)
crack, _, _ = cells(16, jitter=1.4)
crack = (1 - smooth(0, .03, crack + (mid - .5) * .16)) * smooth(.5, .62, noise(2.5))
out.append((grey(.5 * (.62 + grit * .45 + big * .28) * (1 - crack * .65)), grit * .5 - crack * .8))
# 6 grass: thousands of blades, painted back to front
im = Image.new('RGB', (N, N), (62, 66, 50)); d = ImageDraw.Draw(im); hi = Image.new('L', (N, N), 40); dh = ImageDraw.Draw(hi)
for i in range(15000):
    x, y = rng.random(2) * N; a = rng.normal(-np.pi / 2, .9); l = rng.uniform(7, 20); t = i / 15000
    v = 60 + 85 * t + rng.uniform(-18, 18); dry = rng.random() ** 3
    col = (int(v * (.96 + dry * .45)), int(v * (1.05 + dry * .05)), int(v * (.80 + dry * .12)))
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            if -25 < x + ox < N + 25 and -25 < y + oy < N + 25:
                q = [x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l]
                d.line(q, fill=col, width=2 if i % 3 else 1); dh.line(q, fill=int(50 + 200 * t), width=2)
out.append((np.asarray(im) / 255. * .5 / (np.asarray(im).mean() / 255.), np.asarray(hi) / 255.))
# 7 cobbles, 8 stone wall
def stones(count, squash, jitter, gap, spread, hue, joint):
    edge, who, n = cells(count, squash, jitter)
    e = smooth(gap * .3, gap, edge + (mid - .5) * gap * .7)
    dome = np.clip(edge, 0, .8) ** .5
    c = grey(.52 * (.70 + fine * .22 + mid * .28) * (.75 + .25 * dome)) * tint(who, n, spread, hue)
    return c * e[..., None] + (np.array(joint) * (.7 + fine * .5)[..., None]) * (1 - e[..., None]), e * .5 + dome * .8 + mid * .3 + fine * .12
out.append(stones(324, 1.0, .55, .16, .40, .10, (.24, .22, .19)))
out.append(stones(121, 1.7, .8, .12, .46, .16, (.40, .38, .34)))
# 9 soil: furrows
f = np.sin(yy * 2 * np.pi * 6 + (mid - .5) * 1.5) * .5 + .5
out.append((grey(.5 * (.50 + f * .32 + fine * .26 + mid * .28)), f * .9 + mid * .6 + fine * .3))
# 10 metal: ribs, rust streaks
rib = smooth(.35, .65, np.abs(((xx * 12) % 1) - .5) * 2)
rust = smooth(.66, .85, noise(6, (1, .3)))[..., None]
out.append((grey(.5 * (.90 + fine * .10 + big * .14)) * (1 - rust * .5) + np.array([.42, .24, .13]) * rust * .5, fine * .15 + rust[..., 0] * .15))
# 11 sacking
w = (np.sin(xx * 2 * np.pi * 64) * np.sin(yy * 2 * np.pi * 64)) * .5 + .5
out.append((grey(.5 * (.74 + w * .26 + mid * .28)), w * .4 + mid * .5))
# 12 straw
im = Image.new('L', (N, N), 60); d = ImageDraw.Draw(im)
for i in range(7000):
    x, y = rng.random(2) * N; a = rng.normal(0, .5) + (np.pi if i % 2 else 0); l = rng.uniform(15, 50)
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            d.line([x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l], fill=int(rng.uniform(75, 205)), width=2)
s = np.asarray(im) / 255.
out.append((grey(s * .5 / s.mean()), s))
# 13 floorboards
out.append(boards(12, 2, .003, .75))
# 14 inside walls: nearly smooth
out.append((grey(.5 * (.92 + mid * .08 + big * .08 + fine * .03)), mid * .3 + fine * .1))
# 15 concrete slabs
pit = smooth(.74, .8, noise(40, power=1))
out.append((grey(.5 * (.76 + fine * .2 + mid * .16 + big * .16) * (1 - pit * .3)), fine * .3 + mid * .3 - pit * .5))

look = np.zeros((N * 4, N * 4, 3), 'u1'); bump = look.copy()
for i, (c, h) in enumerate(out):
    c = c * .5 / c.mean()                      # all the same brightness: the paint colour decides
    y, x = i // 4 * N, i % 4 * N
    look[y:y + N, x:x + N] = np.clip(c * 255, 0, 255)
    dx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * 1.6; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 1.6
    l = np.sqrt(dx ** 2 + dy ** 2 + 1)
    bump[y:y + N, x:x + N] = np.stack([(dx / l + 1) * 127.5, (dy / l + 1) * 127.5, np.full((N, N), 255)], 2)
Image.fromarray(look).save('textures/village_surfaces.webp', quality=92)
Image.fromarray(bump).save('textures/village_bumps.webp', quality=92)

# --- Plants: two boughs, a whole tree for far away, bark and grass on one picture ---
if len(sys.argv) > 1:
    T = sys.argv[1] + '/'
    a = Image.open(T + 'Broadleaf_Desktop_Atlas.png').convert('RGBA'); far = Image.open(T + 'Broadleaf_Desktop_Atlas_Billboards.png').convert('RGBA')
    sheet = Image.new('RGBA', (1024, 1024))
    def put(im, box):
        im = im.crop(im.split()[3].point(lambda v: 255 if v > 60 else 0).getbbox())
        sheet.paste(im.resize((box[2] - box[0], box[3] - box[1]), Image.LANCZOS), box[:2])
    put(a.crop((0, 0, 1000, 1090)), (4, 4, 508, 508))
    put(a.crop((0, 1150, 1000, 2048)), (516, 4, 1020, 508))
    put(far.crop((683, 738, 1024, 1024)), (4, 516, 508, 1020))
    sheet.paste(Image.open(T + 'BroadleafBark.jpg').convert('RGBA').resize((256, 512)), (512, 512))
    g = Image.new('RGBA', (1024, 1024)); d = ImageDraw.Draw(g)
    for i in range(70):
        x = rng.normal(512, 150); lean = rng.normal(0, 190); tall = rng.uniform(350, 960); v = rng.uniform(.65, 1.15)
        pts = [(x + lean * t * t, 1020 - tall * t) for t in np.linspace(0, 1, 12)]
        for j in range(11):
            d.line([pts[j], pts[j + 1]], fill=(int(98 * v), int(112 * v), int(52 * v), 255), width=int(24 * (1 - j / 11.5)) + 2)
    sheet.paste(g.resize((248, 504), Image.LANCZOS), (772, 516))
    # Spread the leaf colours outwards so the edges don't go dark or white
    px = np.asarray(sheet).astype(float); al = px[..., 3:] / 255; rgb = px[..., :3] * al
    fill, wt = rgb.copy(), al.copy()
    for r in (2, 6, 20, 60):
        b = lambda m, k: np.stack([np.asarray(Image.fromarray(np.clip(m[..., i] * k, 0, 255).astype('u1')).filter(ImageFilter.BoxBlur(r))) / k for i in range(m.shape[2])], 2)
        bw = b(al, 255.); bc = b(rgb, 1.); need = np.clip(1 - wt, 0, 1); ok = bw > .01
        fill += np.where(ok, bc / np.maximum(bw, .01), 0) * need; wt += need * ok
    Image.fromarray(np.dstack([np.clip(fill, 0, 255), px[..., 3]]).astype('u1')).save('textures/plants.webp', quality=92, exact=True)
