"""Step 1 of 2 for the IWS rifle: reads sources/low-poly_fn_iws.glb and writes its triangles, in game
position and size, to build/iws.json. Step 2: godot --headless --path . --script tools/pack_iws.gd"""
import collections, json, struct
import numpy as np
SIZE, GRIP, BORE = 0.186, -1.24, 0.09       # metres per unit, where the hand goes, height of rail lines up at 0.112
RAIL = 0.527
b = open('sources/low-poly_fn_iws.glb', 'rb').read()
n = struct.unpack('<I', b[12:16])[0]
j = json.loads(b[20:20 + n]); data = b[28 + n:]
T = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def acc(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; d = np.dtype(T[a['componentType']]); c = N[a['type']]
    return np.ndarray((a['count'], c), d, data, v.get('byteOffset', 0) + a.get('byteOffset', 0), (v.get('byteStride') or d.itemsize * c, d.itemsize)).copy()
bones = [j['nodes'][k]['name'] for k in j['skins'][0]['joints']]
def part(bone):
    if bone.startswith(('mag_', 'bullet')): return 'mag'
    return 'slide' if bone.startswith(('bolt_', 'charger')) else 'body'
out = {'body': [], 'slide': [], 'mag': []}
for m in j['meshes']:
    if not m['name'].startswith('Cube.012'): continue        # the others are the scope and suppressor
    p = m['primitives'][0]; at = p['attributes']
    pos, nor = acc(at['POSITION']), acc(at['NORMAL'])
    who = acc(at['JOINTS_0'])[np.arange(len(pos)), acc(at['WEIGHTS_0']).argmax(1)]
    paint = np.array(j['materials'][p['material']]['pbrMetallicRoughness'].get('baseColorFactor', [1, 1, 1, 1])[:3])
    paint = np.where(paint < 0.0031, paint * 12.92, 1.055 * paint ** (1 / 2.4) - 0.055)
    tan = paint[0] > paint[2] * 1.25
    colour = np.clip(paint * (1.9 if tan and paint[0] < 0.4 else 1.0) + (0.0 if tan else 0.12), 0, 1).round(3).tolist()
    pos = np.stack([pos[:, 2], pos[:, 1] - RAIL + 0.112 / SIZE, -(pos[:, 0] - GRIP)], 1) * SIZE
    nor = np.stack([nor[:, 2], nor[:, 1], -nor[:, 0]], 1)
    plastic = m['name'] in ('Cube.012_Material.013_0', 'Cube.012_Material.014_0', 'Cube.012_Material.016_0')
    for t in acc(p['indices']).reshape(-1, 3):
        out[part(bones[who[t[0]]])].append([pos[t].round(5).tolist(), nor[t].round(3).tolist(), colour, int(plastic)])
json.dump(out, open('build/iws.json', 'w'))
for k, v in out.items():
    a = np.array([x[0] for x in v]).reshape(-1, 3); print(k, len(v), a.min(0), a.max(0))
