"""Soldiers, step 1 of 2: joins each Rocketbox soldier's textures into one picture and recolours the uniform.
Usage: python3 atlas.py <Microsoft-Rocketbox folder> <output folder>"""
import sys, glob
import numpy as np
from PIL import Image, ImageFilter
src, out = sys.argv[1:3]
PLACES = {'body': (0, 0, 1024, 1024), 'head': (1024, 0, 1024, 1024), 'helmet': (0, 1024, 1024, 1024), 'equipment': (1024, 1024, 1024, 512), 'extra': (1024, 1536, 512, 512)}
for number, code in ((1, 'sm002'), (3, 'sm004'), (4, 'sm005')):
    sheet = Image.new('RGB', (2048, 2048), (40, 38, 34))
    for f in glob.glob(f'{src}/Assets/Avatars/Professions/Military_Male_0{number}/Textures/{code}_*color*.tga'):
        part = next((p for p in PLACES if f'_{p}_' in f), 'extra')
        x, y, w, h = PLACES[part]
        im = Image.open(f).convert('RGB').resize((w, h), Image.LANCZOS)
        a = np.asarray(im).astype(float) / 255
        if part in ('body', 'helmet', 'equipment'):
            light = a.mean(2, keepdims=True)
            cloth = np.clip((0.34 - (a.max(2) - a.min(2)) / np.maximum(a.max(2), 0.01)) / 0.08, 0, 1)[..., None]
            tint = np.clip(light * 1.12 - 0.07, 0, 1) * np.array([0.74, 0.62, 0.46])
            a = a * (1 - cloth) + tint * cloth
            if part == 'body':                       # an armband where the flags were
                top, bottom = (0.475, 0.625) if number == 3 else (0.505, 0.635)
                soft = np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(9))).astype(float)[..., None] / 255
                for left, right in ((0.0, 0.265), (0.745, 1.0)):
                    r = np.s_[int(top * h):int(bottom * h), int(left * w):int(right * w)]
                    a[r] = np.clip(soft[r] * 1.5 + 0.15, 0, 1) * np.array([0.60, 0.07, 0.06])
        sheet.paste(Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8')), (x, y))
    sheet.save(f'{out}/soldier_{number}.webp', quality=88)
