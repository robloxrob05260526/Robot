"""最小化 glTF 2.0 讀寫：把任意 GLB 攤平成世界座標三角網，並輸出 Godot 可匯入的 GLB。"""
import io, json, struct
import numpy as np
from PIL import Image

Image.MAX_IMAGE_PIXELS = None
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Gltf:
    def __init__(self, path):
        b = open(path, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        self.j = json.loads(b[20:20 + n])
        self.bin = b[28 + n:]

    def acc(self, i):
        a = self.j["accessors"][i]
        t, c = CT[a["componentType"]], NC[a["type"]]
        if "bufferView" not in a:
            return np.zeros((a["count"], c), np.float32)
        v = self.j["bufferViews"][a["bufferView"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        st, sz = v.get("byteStride", 0), np.dtype(t).itemsize * c
        if st and st != sz:
            raw = np.frombuffer(self.bin, np.uint8, st * (a["count"] - 1) + sz, o)
            r = np.lib.stride_tricks.as_strided(raw, (a["count"], sz), (st, 1)).copy().view(t)
        else:
            r = np.frombuffer(self.bin, t, a["count"] * c, o).reshape(-1, c)
        if a.get("normalized"):
            r = r.astype(np.float32) / np.iinfo(t).max
        return r.reshape(-1, c)

    def image(self, i):
        v = self.j["bufferViews"][self.j["images"][i]["bufferView"]]
        o = v.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.bin[o:o + v["byteLength"]]))

    def tex(self, t):
        return None if t is None else self.image(self.j["textures"][t["index"]]["source"])

    def local(self, n):
        if "matrix" in n:
            return np.array(n["matrix"], float).reshape(4, 4).T
        m = np.eye(4)
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        m[:3, :3] *= np.array(n.get("scale", [1, 1, 1]))
        m[:3, 3] = n.get("translation", [0, 0, 0])
        return m

    def flat(self):
        """回傳 [(節點名, 位置, 法線, UV, 三角索引, 材質編號)]"""
        N, W, out = self.j["nodes"], {}, []

        def walk(i, m):
            W[i] = m @ self.local(N[i])
            for c in N[i].get("children", []):
                walk(c, W[i])

        for r in self.j["scenes"][self.j.get("scene", 0)]["nodes"]:
            walk(r, np.eye(4))
        for i, m in W.items():
            if "mesh" not in N[i]:
                continue
            for p in self.j["meshes"][N[i]["mesh"]]["primitives"]:
                A = p["attributes"]
                if p.get("mode", 4) != 4:
                    continue
                v = self.acc(A["POSITION"]).astype(float)
                n = self.acc(A["NORMAL"]).astype(float) if "NORMAL" in A else None
                uv = self.acc(A["TEXCOORD_0"]).astype(np.float32) if "TEXCOORD_0" in A else np.zeros((len(v), 2), np.float32)
                f = self.acc(p["indices"]).astype(np.int64).reshape(-1, 3) if "indices" in p else np.arange(len(v)).reshape(-1, 3)
                if "skin" in N[i] and "JOINTS_0" in A:
                    s = self.j["skins"][N[i]["skin"]]
                    ib = self.acc(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
                    J = np.stack([W[k] @ ib[q] for q, k in enumerate(s["joints"])])
                    M = np.einsum("vk,vkij->vij", self.acc(A["WEIGHTS_0"]).astype(float), J[self.acc(A["JOINTS_0"]).astype(int)])
                else:
                    M = np.broadcast_to(m, (len(v), 4, 4))
                v = np.einsum("vij,vj->vi", M[:, :3, :3], v) + M[:, :3, 3]
                if n is None:
                    n = np.zeros_like(v)
                    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
                    for k in range(3):
                        np.add.at(n, f[:, k], fn)
                else:
                    n = np.einsum("vij,vj->vi", np.linalg.inv(M[:, :3, :3]).transpose(0, 2, 1), n)
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
                if np.linalg.det(m[:3, :3]) < 0:
                    f = f[:, ::-1]
                out.append((N[i].get("name", str(i)), v, n, uv, f, p.get("material", -1)))
        return out


def write(path, nodes, extras=None):
    """nodes: [(名稱, 位移, v, n, uv, f, 材質名)]；材質只留名稱，由遊戲端指派。"""
    j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "materials": []}
    if extras:
        j["asset"]["extras"] = extras
    buf, mats = bytearray(), {}

    def put(a, tp, target):
        while len(buf) % 4:
            buf.append(0)
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, "target": target})
        buf.extend(a.tobytes())
        r = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126 if a.dtype == np.float32 else 5125, "count": len(a) if tp != "SCALAR" else a.size, "type": tp}
        if tp == "VEC3":
            r["min"], r["max"] = a.min(0).tolist(), a.max(0).tolist()
        j["accessors"].append(r)
        return len(j["accessors"]) - 1

    for name, pos, v, n, uv, f, mat in nodes:
        if mat not in mats:
            mats[mat] = len(mats)
            j["materials"].append({"name": mat})
        P = {"attributes": {"POSITION": put(v.astype(np.float32), "VEC3", 34962), "NORMAL": put(n.astype(np.float32), "VEC3", 34962), "TEXCOORD_0": put(uv.astype(np.float32), "VEC2", 34962)}, "indices": put(f.astype(np.uint32), "SCALAR", 34963), "material": mats[mat]}
        j["meshes"].append({"name": name, "primitives": [P]})
        j["nodes"].append({"name": name, "mesh": len(j["meshes"]) - 1, "translation": [float(x) for x in pos]})
    j["buffers"] = [{"byteLength": len(buf)}]
    s = json.dumps(j).encode()
    s += b" " * (-len(s) % 4)
    buf += b"\0" * (-len(buf) % 4)
    open(path, "wb").write(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(s) + len(buf), len(s), b"JSON") + s + struct.pack("<I4s", len(buf), b"BIN\0") + buf)
