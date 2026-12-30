"""Makes the gun surface textures: brushed, lightly scratched metal and pebbled polymer.
Run from the repo folder: python3 tools/make_textures.py   (needs numpy and Pillow)"""
import numpy as np
from PIL import Image
N = 512
rng = np.random.default_rng(4)
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)

def noise(low, high, stretch=1.0):
    """Seamless noise with details between N/high and N/low pixels across."""
    r = np.hypot(fx * stretch, fy)
    band = np.exp(-((np.log(np.maximum(r, 0.5)) - np.log((low * high) ** 0.5)) / (np.log(high / low) / 2 + 0.1)) ** 2)
    out = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * band).real
    return out / out.std()

def scratches(count, longest):
    out = np.zeros((N, N))
    for _ in range(count):
        x, y, a = rng.uniform(0, N), rng.uniform(0, N), rng.normal(0.25, 0.5)
        depth = rng.uniform(0.2, 1.0)
        for t in range(int(rng.uniform(15, longest))):
            out[int(y + t * np.sin(a)) % N, int(x + t * np.cos(a)) % N] = depth
    return out

def save(name, height, bump, albedo, rough):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * bump
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * bump
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype('uint8')).save(f'textures/{name}_normal.png')
    a = np.clip(albedo, 0, 1)
    Image.fromarray((np.dstack([a, a, a]) * 255).astype('uint8')).save(f'textures/{name}_albedo.png')
    r = np.clip(rough, 0.05, 1)
    Image.fromarray((np.dstack([np.ones_like(r), r, np.zeros_like(r)]) * 255).astype('uint8')).save(f'textures/{name}_rough.png')

cloud, grain, brushed = noise(2, 10), noise(120, 240), noise(30, 200, 0.12)
marks = scratches(130, 90)
save('metal', grain * 0.35 + brushed * 0.25 - marks * 1.6, 0.10,
     0.74 + cloud * 0.035 + grain * 0.02 + brushed * 0.02 + marks * 0.20, 0.46 + cloud * 0.05 + grain * 0.03 - marks * 0.12)
pebble = np.tanh(noise(48, 80) * 1.4)
save('polymer', pebble, 0.30, 0.76 + noise(2, 8) * 0.02 + pebble * 0.05, 0.70 + pebble * 0.05)
