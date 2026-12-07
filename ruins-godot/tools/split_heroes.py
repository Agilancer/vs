"""Bellmourn heroes -> Godot. Each hero GLB from the bm repo is one skinned mesh whose triangles are tagged by armour
piece (scene extras 'pieces'). This writes each hero again with one skinned mesh per slot (helm, shoulders, chest, arms,
legs, boots), so Godot can show, hide and swap a slot between bodies of the same class and sex.
usage: py -3.12 split_heroes.py <bm heroes dir> <out dir>"""
import json, struct, sys, os, glob
import numpy as np

SLOTS = ['helm', 'shoulders', 'chest', 'arms', 'legs', 'boots']
SLOT_OF = {'mail': 'chest'}
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def read_glb(path):
    b = open(path, 'rb').read()
    jl = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    o = 20 + jl
    bl = struct.unpack('<I', b[o:o + 4])[0]
    return j, b[o + 8:o + 8 + bl]


def acc_array(j, binb, i):
    a = j['accessors'][i]
    bv = j['bufferViews'][a['bufferView']]
    dt = np.dtype(CT[a['componentType']])
    n = NC[a['type']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride', 0)
    if stride and stride != dt.itemsize * n:
        raw = np.frombuffer(binb, np.uint8, a['count'] * stride, off).reshape(a['count'], stride)
        return raw[:, :dt.itemsize * n].copy().view(dt).reshape(a['count'], n)
    return np.frombuffer(binb, dt, a['count'] * n, off).reshape(a['count'], n).copy()


class Out:
    def __init__(self):
        self.bin = bytearray(); self.views = []; self.accs = []

    def view(self, data, target=None):
        while len(self.bin) % 4: self.bin.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(data)}
        if target: v['target'] = target
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def acc(self, arr, ctype, typ, target=None, minmax=False, normalized=False):
        arr = np.ascontiguousarray(arr)
        vi = self.view(arr.tobytes(), target)
        a = {'bufferView': vi, 'componentType': ctype, 'count': int(arr.shape[0]), 'type': typ}
        if normalized: a['normalized'] = True
        if minmax:
            a['min'] = [float(x) for x in arr.min(0)]; a['max'] = [float(x) for x in arr.max(0)]
        self.accs.append(a)
        return len(self.accs) - 1


def split(path, out_path):
    j, binb = read_glb(path)
    ex = j['scenes'][0].get('extras', {})
    mesh_i = next(i for i, m in enumerate(j['meshes']) if 'JOINTS_0' in m['primitives'][0]['attributes'])
    prim = j['meshes'][mesh_i]['primitives'][0]
    attrs = {k: acc_array(j, binb, v) for k, v in prim['attributes'].items() if not k.startswith('_')}
    attr_meta = {k: j['accessors'][v] for k, v in prim['attributes'].items() if not k.startswith('_')}
    idx = acc_array(j, binb, prim['indices']).reshape(-1)
    tris = idx.reshape(-1, 3)
    tri_slot = np.full(len(tris), -1, np.int32)
    for p in ex.get('pieces', []):
        s = p['name'].split('_')[0]
        s = SLOT_OF.get(s, s)
        tri_slot[p['tstart']:p['tstart'] + p['tcount']] = SLOTS.index(s) if s in SLOTS else len(SLOTS)
    o = Out()
    # keep images and the skins' inverse bind matrices
    for im in j.get('images', []):
        bv = j['bufferViews'][im['bufferView']]
        im['bufferView'] = o.view(binb[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']])
    for sk in j.get('skins', []):
        if 'inverseBindMatrices' in sk:
            sk['inverseBindMatrices'] = o.acc(acc_array(j, binb, sk['inverseBindMatrices']), 5126, 'MAT4')
    meshes, slot_nodes = [], []
    names = SLOTS + ['body']
    for si, sname in enumerate(names):
        t = tris[tri_slot == (si if sname != 'body' else len(SLOTS))] if sname != 'body' else tris[(tri_slot == len(SLOTS)) | (tri_slot < 0)]
        if len(t) == 0: continue
        used, inv = np.unique(t.reshape(-1), return_inverse=True)
        new_idx = inv.astype(np.uint32 if len(used) > 65535 else np.uint16)
        pa = {}
        for k, arr in attrs.items():
            m = attr_meta[k]
            sub = arr[used]
            pa[k] = o.acc(sub, m['componentType'], m['type'], 34962, minmax=(k == 'POSITION'), normalized=m.get('normalized', False))
        ia = o.acc(new_idx, 5125 if new_idx.dtype == np.uint32 else 5123, 'SCALAR', 34963)
        meshes.append({'name': 'slot_' + sname, 'primitives': [{'attributes': pa, 'indices': ia, 'material': prim.get('material', 0)}]})
        slot_nodes.append((sname, len(meshes) - 1))
    # replace the old mesh node with one node per slot, under the same parent
    old = next(i for i, n in enumerate(j['nodes']) if n.get('mesh') == mesh_i)
    skin = j['nodes'][old].get('skin', 0)
    parent = next((i for i, n in enumerate(j['nodes']) if old in n.get('children', [])), None)
    j['nodes'][old] = {'name': 'slots'}
    kids = []
    for sname, mi in slot_nodes:
        j['nodes'].append({'name': 'slot_' + sname, 'mesh': mi, 'skin': skin})
        kids.append(len(j['nodes']) - 1)
    if parent is None:
        j['scenes'][0]['nodes'] += kids
    else:
        j['nodes'][parent]['children'] += kids
    j['meshes'] = meshes
    j['accessors'] = o.accs
    j['bufferViews'] = o.views
    while len(o.bin) % 4: o.bin.append(0)
    j['buffers'] = [{'byteLength': len(o.bin)}]
    j['scenes'][0]['extras'] = {k: v for k, v in ex.items() if k not in ('pieces', 'backProbes')}
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    total = 12 + 8 + len(js) + 8 + len(o.bin)
    with open(out_path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(o.bin), 0x004E4942)); f.write(o.bin)
    return {'slots': [s for s, _ in slot_nodes], 'height': ex.get('height', 1.8), 'pelvisBase': ex.get('pelvisBase'),
            'pelvisRest': ex.get('pelvisRest'), 'motionScale': ex.get('motionScale', 1.0)}


if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    meta = {}
    for f in sorted(glob.glob(os.path.join(src, '*.glb'))):
        hid = os.path.splitext(os.path.basename(f))[0]
        meta[hid] = split(f, os.path.join(dst, hid + '.glb'))
        print(hid, meta[hid]['slots'], os.path.getsize(os.path.join(dst, hid + '.glb')))
    json.dump(meta, open(os.path.join(dst, 'bodies.json'), 'w'), indent=1)
