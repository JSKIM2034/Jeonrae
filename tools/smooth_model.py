# 사용: python3 -I tools/smooth_model.py 원본.glb 결과.glb [각도=70]  (2026-12-02 주인공 둘에 씀, 다른 인물에도 쓸 수 있어요)
# 주인공 얼굴 깨짐 보정: (1) 같은 자리 꼭짓점의 법선을 각도 제한으로 부드럽게 (조각난 면 음영 없애기)
# (2) 그림 조각(UV 섬) 사이 틈을 가까운 조각 색으로 메우기 (멀리서 금이 가 보이는 것 막기)
import sys, json, struct, io, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
src, dst = sys.argv[1], sys.argv[2]
ang = float(sys.argv[3]) if len(sys.argv) > 3 else 70.0
b = open(src, 'rb').read()
jl = struct.unpack('<I', b[12:16])[0]
j = json.loads(b[20:20 + jl])
bin_off = 20 + jl + 8
binlen = struct.unpack('<I', b[20 + jl:24 + jl])[0]
BIN = bytearray(b[bin_off:bin_off + binlen])
def view(i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    assert bv.get('byteStride', 0) in (0, n * np.dtype(dt).itemsize)
    arr = np.frombuffer(BIN, dtype=dt, count=a['count'] * n, offset=o)
    return (arr.reshape(-1, n) if n > 1 else arr), o
tri_uv = []
for m in j['meshes']:
    for p in m['primitives']:
        P, _ = view(p['attributes']['POSITION'])
        N, noff = view(p['attributes']['NORMAL'])
        UV, _ = view(p['attributes']['TEXCOORD_0'])
        I, _ = view(p['indices'])
        T = I.reshape(-1, 3).astype(np.int64)
        P = P.astype(np.float64); N0 = N.astype(np.float64)
        fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])  # 넓이 가중
        key = np.round(P, 5)
        _, grp = np.unique(key, axis=0, return_inverse=True)
        grp = grp.ravel()
        # 위치 그룹마다 닿는 면 목록
        from collections import defaultdict
        faces_of = defaultdict(list)
        for fi, t in enumerate(T):
            for v in t:
                faces_of[grp[v]].append(fi)
        unit_fn = fn / np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
        cosl = np.cos(np.radians(ang))
        newN = np.zeros_like(N0)
        for v in range(len(P)):
            fl = faces_of[grp[v]]
            ref = N0[v] / max(np.linalg.norm(N0[v]), 1e-12)
            s = np.zeros(3)
            for fi in fl:
                if unit_fn[fi] @ ref > cosl:
                    s += fn[fi]
            if np.linalg.norm(s) < 1e-12:
                s = ref
            newN[v] = s / np.linalg.norm(s)
        BIN[noff:noff + newN.size * 4] = newN.astype(np.float32).tobytes()
        tri_uv += [UV[t] for t in T]
# 그림 틈 메우기
img = j['images'][0]; ibv = j['bufferViews'][img['bufferView']]
io_ = ibv.get('byteOffset', 0)
im = Image.open(io.BytesIO(bytes(BIN[io_:io_ + ibv['byteLength']]))).convert('RGB')
W, H = im.size
mask = Image.new('L', (W, H), 0); d = ImageDraw.Draw(mask)
for t in tri_uv:
    d.polygon([(float(u) * W, float(v) * H) for u, v in t], fill=255)  # glTF UV: v=0 위
m = np.asarray(mask) > 0
core = ndimage.binary_erosion(m, iterations=1)
arr = np.asarray(im).astype(np.float32)
idx = ndimage.distance_transform_edt(~core, return_distances=False, return_indices=True)
filled = arr[idx[0], idx[1]]
res = np.where(core[..., None], arr, filled).clip(0, 255).astype(np.uint8)
buf = io.BytesIO(); Image.fromarray(res).save(buf, 'JPEG', quality=92)
newimg = buf.getvalue()
print('uv coverage %.2f' % m.mean())
Image.fromarray(res).save(dst.replace('.glb', '_tex.png'))
# 새 BIN: 버퍼 뷰를 차례로 다시 붙여요 (그림만 바뀜)
out = bytearray()
for k, bv in enumerate(j['bufferViews']):
    o = bv.get('byteOffset', 0)
    data = newimg if k == img['bufferView'] else bytes(BIN[o:o + bv['byteLength']])
    while len(out) % 4:
        out += b'\x00'
    bv['byteOffset'] = len(out); bv['byteLength'] = len(data)
    out += data
while len(out) % 4:
    out += b'\x00'
j['buffers'][0]['byteLength'] = len(out)
js = json.dumps(j, separators=(',', ':')).encode()
while len(js) % 4:
    js += b' '
total = 12 + 8 + len(js) + 8 + len(out)
with open(dst, 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, total))
    f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
    f.write(struct.pack('<II', len(out), 0x004E4942)); f.write(out)
print('wrote', dst, total)
