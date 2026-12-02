"""Карта міста Заставна з даних OpenStreetMap (© учасники OpenStreetMap, ODbL).

Вхід: tools/city/zastavna.osm (вивантаження з api.openstreetmap.org/api/0.6/map?bbox=...)
      tools/city/ms_buildings.geojsonl.gz — контури будівель Microsoft Global ML Building Footprints (ODbL),
      вирізка по межах міста: додаємо ті, яких немає в OSM (у OSM для Заставни намальовано лише частину хат)
Вихід:
  assets/city/map.png   — 1 піксель = 1 метр (сірі відтінки = тип землі); у грі шейдер малює з неї землю
  assets/city/city.json — будівлі (контур у пікселях гри, висота стін, кольори, гребінь даху),
                          дерева, ополонки, точки: старт, пошта, ратуша
Запуск: python3 tools/gen_city.py   (pillow, numpy, scipy)
"""
import json, math, os, zlib
import xml.etree.ElementTree as ET
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "city", "zastavna.osm")
OUT = os.path.join(HERE, "..", "assets", "city")

# ділянка карти (усе місто разом зі ставками на півночі)
LON0, LON1 = 25.8255, 25.8606
LAT0, LAT1 = 48.5087, 48.5370
M_PER_TILE = 3.0
TILE = 32
PX_PER_M = TILE / M_PER_TILE
LAT_MID = (LAT0 + LAT1) / 2
MX = 111320.0 * math.cos(math.radians(LAT_MID))   # метрів у градусі довготи
MY = 111200.0
W = int((LON1 - LON0) * MX / M_PER_TILE)
H = int((LAT1 - LAT0) * MY / M_PER_TILE)
S = 3                                                  # пікселів карти на тайл: 1 піксель = 1 м
PLAZA = (300, 190)                                     # півосі площі перед ратушею, пікселі гри


# типи землі (R у map.png)
SNOW, ROAD, STREET, PAVER, TRACK, ICE, FIELD, GRASS, FOREST, YARD, CEMETERY = range(11)
EDGE_GROUP = {ROAD: 1, STREET: 1, PAVER: 2, TRACK: 3, ICE: 4}   # у цих — краї зі снігом


def to_m(lon, lat):
    return (lon - LON0) * MX, (LAT1 - lat) * MY


def to_s(lon, lat):
    x, y = to_m(lon, lat)
    return x / M_PER_TILE * S, y / M_PER_TILE * S


def to_px(lon, lat):
    x, y = to_m(lon, lat)
    return x * PX_PER_M, y * PX_PER_M


def load():
    root = ET.parse(SRC).getroot()
    nodes = {}
    node_tags = []
    for n in root.iter("node"):
        nodes[n.get("id")] = (float(n.get("lon")), float(n.get("lat")))
        tags = {t.get("k"): t.get("v") for t in n.iter("tag")}
        if tags:
            node_tags.append((nodes[n.get("id")], tags))
    ways = {}
    for w in root.iter("way"):
        tags = {t.get("k"): t.get("v") for t in w.iter("tag")}
        pts = [nodes[r.get("ref")] for r in w.iter("nd") if r.get("ref") in nodes]
        ways[w.get("id")] = (pts, tags)
    rels = []
    for r in root.iter("relation"):
        tags = {t.get("k"): t.get("v") for t in r.iter("tag")}
        if tags.get("type") != "multipolygon":
            continue
        outers = [ways[m.get("ref")][0] for m in r.iter("member")
                  if m.get("type") == "way" and m.get("role") in ("outer", "") and m.get("ref") in ways]
        inners = [ways[m.get("ref")][0] for m in r.iter("member")
                  if m.get("type") == "way" and m.get("role") == "inner" and m.get("ref") in ways]
        rels.append((join_rings(outers), join_rings(inners), tags))
    return node_tags, ways, rels


def join_rings(parts):
    """Склеює шматки контуру мультиполігона в замкнені кільця."""
    parts = [list(p) for p in parts if len(p) >= 2]
    rings = []
    while parts:
        ring = parts.pop(0)
        changed = True
        while ring[0] != ring[-1] and changed:
            changed = False
            for i, p in enumerate(parts):
                if p[0] == ring[-1]:
                    ring += p[1:]
                elif p[-1] == ring[-1]:
                    ring += p[::-1][1:]
                elif p[-1] == ring[0]:
                    ring = p[:-1] + ring
                elif p[0] == ring[0]:
                    ring = p[::-1][:-1] + ring
                else:
                    continue
                parts.pop(i)
                changed = True
                break
        rings.append(ring)
    return rings


def area_type(tags):
    lu, nat, lei, am = tags.get("landuse"), tags.get("natural"), tags.get("leisure"), tags.get("amenity")
    if nat == "water" or lu in ("reservoir", "basin") or tags.get("water"):
        return ICE
    if lu in ("forest",) or nat in ("wood", "scrub"):
        return FOREST
    if lu in ("farmland", "allotments", "orchard", "farmyard", "meadow") :
        return FIELD
    if lu in ("grass", "recreation_ground", "village_green") or nat in ("grassland",) or lei in ("park", "garden"):
        return GRASS
    if lu in ("cemetery",) or am == "grave_yard":
        return CEMETERY
    if lu in ("industrial", "railway", "garages") or am in ("parking",) or lei in ("stadium", "pitch", "sports_centre"):
        return YARD
    return None


ROAD_W = {  # ширина в метрах і тип
    "primary": (10, ROAD), "secondary": (9, ROAD), "tertiary": (8, ROAD), "trunk": (11, ROAD),
    "residential": (6, STREET), "unclassified": (6, STREET), "living_street": (5, STREET),
    "service": (4, STREET), "track": (3.5, TRACK), "footway": (3, PAVER), "pedestrian": (6, PAVER),
    "path": (2.5, TRACK), "steps": (3, PAVER), "cycleway": (3, PAVER),
}


def rasterize(ways, rels):
    img = Image.new("L", (W * S, H * S), SNOW)
    d = ImageDraw.Draw(img)
    polys = []   # (тип, кільце, внутрішні)
    for pts, tags in ways.values():
        if len(pts) >= 4 and pts[0] == pts[-1] and "building" not in tags:
            t = area_type(tags)
            if t is not None:
                polys.append((t, [pts], []))
    for outers, inners, tags in rels:
        t = area_type(tags)
        if t is not None:
            polys.append((t, outers, inners))
    order = [GRASS, FIELD, FOREST, CEMETERY, YARD, ICE]
    for t in order:
        for tt, outers, inners in polys:
            if tt != t:
                continue
            for ring in outers:
                if len(ring) >= 3:
                    d.polygon([to_s(*p) for p in ring], fill=t)
            for ring in inners:
                if len(ring) >= 3:
                    d.polygon([to_s(*p) for p in ring], fill=SNOW)
    # річки й струмки — замерзлі
    for pts, tags in ways.values():
        ww = tags.get("waterway")
        if ww in ("river", "stream", "canal", "ditch", "drain") and len(pts) >= 2:
            wm = {"river": 12, "stream": 6, "canal": 6}.get(ww, 3)
            d.line([to_s(*p) for p in pts], fill=ICE, width=max(1, int(wm / M_PER_TILE * S)), joint="curve")
    # дороги: спершу вужчі, потім ширші поверх
    roads = [(ROAD_W[tags["highway"]], pts) for pts, tags in ways.values()
             if tags.get("highway") in ROAD_W and len(pts) >= 2 and tags.get("area") != "yes"]
    roads.sort(key=lambda r: r[0][0])
    for (wm, t), pts in roads:
        d.line([to_s(*p) for p in pts], fill=t, width=max(2, int(round(wm / M_PER_TILE * S))), joint="curve")
    a = np.asarray(img)
    fine = a.copy()
    # з надвибірки в тайли: дороги й лід виграють, якщо їх у тайлі хоч трохи
    blocks = a.reshape(H, S, W, S).transpose(0, 2, 1, 3).reshape(H, W, S * S)
    counts = np.stack([(blocks == t).sum(axis=2) for t in range(11)], axis=2)
    out = counts.argmax(axis=2).astype(np.uint8)
    for t, need in ((ICE, 7), (TRACK, 6), (PAVER, 6), (STREET, 6), (ROAD, 6)):
        out[counts[..., t] >= need] = t
    return out, fine


def edge_masks(ground):
    """G-канал: для доріг/льоду — маска сусідів тієї ж групи (N=1, E=2, S=4, W=8), інакше — випадковий варіант."""
    grp = np.zeros_like(ground)
    for t, g in EDGE_GROUP.items():
        grp[ground == t] = g
    pad = np.pad(grp, 1, mode="edge")
    same = lambda dy, dx: pad[1 + dy:1 + dy + H, 1 + dx:1 + dx + W] == grp
    mask = same(-1, 0) * 1 + same(0, 1) * 2 + same(1, 0) * 4 + same(0, -1) * 8
    rng = np.random.default_rng(7)
    var = rng.integers(0, 4, size=ground.shape)
    g = np.where(grp > 0, mask, var).astype(np.uint8)
    return g


def poly_area(pts):
    s = 0.0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        s += x0 * y1 - x1 * y0
    return s / 2.0


def simplify(pts, tol=1.0):
    """Прибирає майже прямі вершини (у пікселях гри)."""
    out = list(pts)
    changed = True
    while changed and len(out) > 3:
        changed = False
        for i in range(len(out)):
            a, b, c = out[i - 1], out[i], out[(i + 1) % len(out)]
            cross = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
            base = math.hypot(c[0] - a[0], c[1] - a[1]) or 1.0
            if cross / base < tol or (a == b):
                out.pop(i)
                changed = True
                break
    return out


def min_rect(pts):
    """Мінімальний прямокутник навколо контуру: (центр, довга вісь (одинична), довжина, ширина)."""
    best = None
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        ex, ey = x1 - x0, y1 - y0
        ln = math.hypot(ex, ey)
        if ln < 1e-6:
            continue
        ux, uy = ex / ln, ey / ln
        us = [x * ux + y * uy for x, y in pts]
        vs = [-x * uy + y * ux for x, y in pts]
        a = (max(us) - min(us)) * (max(vs) - min(vs))
        if best is None or a < best[0]:
            cu, cv = (max(us) + min(us)) / 2, (max(vs) + min(vs)) / 2
            cx, cy = cu * ux - cv * uy, cu * uy + cv * ux
            L, Wd = max(us) - min(us), max(vs) - min(vs)
            axis = (ux, uy) if L >= Wd else (-uy, ux)
            best = (a, (cx, cy), axis, max(L, Wd), min(L, Wd))
    return best[1:]


WALLS = [(236, 226, 200), (222, 206, 170), (214, 224, 206), (226, 214, 226), (238, 238, 232),
         (212, 196, 168), (200, 210, 224), (232, 216, 190)]
ROOFS = [(150, 70, 56), (120, 82, 62), (92, 100, 112), (62, 112, 82), (140, 58, 60), (72, 82, 100), (110, 64, 48)]


def buildings(ways, node_tags):
    # які будівлі — церкви, школи тощо (тег на самій будівлі або точка всередині)
    out = []
    for wid, (pts, tags) in ways.items():
        if "building" not in tags or len(pts) < 4 or pts[0] != pts[-1]:
            continue
        ring = pts[:-1]
        lons = [p[0] for p in ring]; lats = [p[1] for p in ring]
        if max(lons) < LON0 or min(lons) > LON1 or max(lats) < LAT0 or min(lats) > LAT1:
            continue
        px = [to_px(*p) for p in ring]
        px = [(round(x), round(y)) for x, y in px]
        if poly_area(px) < 0:
            px = px[::-1]                     # за годинниковою стрілкою (y вниз) — зовнішня нормаль праворуч
        px = simplify(px)
        if len(px) < 3:
            continue
        area_m2 = abs(poly_area(px)) / PX_PER_M ** 2
        kind = "house"
        b, am = tags.get("building"), tags.get("amenity")
        levels = None
        if tags.get("building:levels", "").isdigit():
            levels = int(tags["building:levels"])
        if am == "place_of_worship" or b in ("church", "chapel"):
            kind = "church"
        elif b in ("apartments",) or "житлобуд" in tags.get("name", ""):
            kind = "apartments"
        elif am in ("school", "kindergarten") or b in ("school", "kindergarten"):
            kind = "school"
        elif b in ("industrial", "warehouse", "garage", "garages", "shed", "roof") or area_m2 > 900:
            kind = "industrial" if area_m2 > 60 else "shed"
        elif area_m2 < 30:
            kind = "shed"
        elif area_m2 > 260:
            kind = "public"
        if levels is None:
            levels = {"shed": 0.7, "house": 1, "public": 2, "industrial": 1.3, "school": 3,
                      "church": 2.4, "apartments": 5}[kind]
            if kind == "house" and area_m2 > 150:
                levels = 2
        h = int(round(levels * 30))
        seed = zlib.crc32(wid.encode())
        if kind in ("house", "public"):
            wall, roof = WALLS[seed % len(WALLS)], ROOFS[(seed >> 8) % len(ROOFS)]
        elif kind == "shed":
            wall, roof = (150, 128, 104), (104, 108, 116)
        elif kind == "apartments":
            wall, roof = (206, 204, 198), (128, 128, 132)
        elif kind == "school":
            wall, roof = (236, 214, 170), (130, 70, 60)
        elif kind == "church":
            wall, roof = (244, 240, 232), (64, 140, 112)
        else:
            wall, roof = (176, 182, 190), (116, 124, 134)
        (cx, cy), axis, L, Wd = min_rect(px)
        ridge = None
        if kind in ("house", "public", "school", "church", "shed") and L > 1.12 * Wd:
            half = (L - Wd) / 2 if kind in ("public", "school") else L / 2 - 3
            ridge = [round(cx - axis[0] * half), round(cy - axis[1] * half),
                     round(cx + axis[0] * half), round(cy + axis[1] * half)]
        elif kind in ("house", "shed"):
            ridge = [round(cx), round(cy), round(cx), round(cy)]       # шатровий дах — вершина посередині
        out.append({"p": [v for xy in px for v in xy], "h": h, "k": kind, "w": list(wall), "r": list(roof),
                    "rg": ridge, "n": tags.get("name", "")})
    return out


MS_SRC = os.path.join(HERE, "city", "ms_buildings.geojsonl.gz")


def add_ms_buildings(blds, ground, plaza=None):
    """Додає будинки Microsoft, які не перекриваються з будівлями OSM і не стоять на дорозі чи льоду."""
    import gzip
    if not os.path.exists(MS_SRC):
        return 0
    occ = building_mask(blds)
    occ = nd.binary_dilation(occ, iterations=1)
    k = S / TILE
    ways = {}
    for i, line in enumerate(gzip.open(MS_SRC, "rt")):
        ring = [tuple(p) for p in json.loads(line)]
        if ring[0] != ring[-1]:
            ring.append(ring[0])
        ways["ms%d" % i] = (ring, {"building": "yes"})
    extra = buildings(ways, [])
    added = 0
    for b in extra:
        xs, ys = b["p"][0::2], b["p"][1::2]
        img = Image.new("L", (W * S, H * S), 0) if False else None
        x0, x1 = max(0, int(min(xs) * k)), min(W * S - 1, int(max(xs) * k) + 1)
        y0, y1 = max(0, int(min(ys) * k)), min(H * S - 1, int(max(ys) * k) + 1)
        if x1 <= x0 or y1 <= y0:
            continue
        if occ[y0:y1 + 1, x0:x1 + 1].mean() > 0.12:
            continue                                     # уже є в OSM
        cx, cy = sum(xs) / len(xs), sum(ys) / len(ys)
        if plaza and ((cx - plaza[0]) / (PLAZA[0] + 60)) ** 2 + ((cy - plaza[1]) / (PLAZA[1] + 60)) ** 2 <= 1.0:
            continue                                     # площу лишаємо вільною
        g = ground[min(H - 1, int(cy // TILE)), min(W - 1, int(cx // TILE))]
        if g in (ROAD, STREET, ICE):
            continue
        blds.append(b)
        added += 1
    return added


def building_mask(blds):
    img = Image.new("L", (W * S, H * S), 0)
    d = ImageDraw.Draw(img)
    k = S / TILE
    for b in blds:
        pts = [(b["p"][i] * k, b["p"][i + 1] * k) for i in range(0, len(b["p"]), 2)]
        d.polygon(pts, fill=255)
    return np.asarray(img) > 0


def trees(ground, bmask):
    """Дерева: садки біля хат, ліси, парки, уздовж річок. Не на дорогах, льоду і не впритул до будівель."""
    rng = np.random.default_rng(2026)
    near_b = nd.binary_dilation(bmask, iterations=int(4 / M_PER_TILE * S))     # 4 м від стін
    near_house = nd.binary_dilation(bmask, iterations=int(25 / M_PER_TILE * S)) # садиби
    ice = ground == ICE
    near_ice = nd.binary_dilation(ice, iterations=3)
    out = []
    step = 2                                                                    # тайли (6 м)
    for ty in range(1, H - 1, step):
        for tx in range(1, W - 1, step):
            jx, jy = rng.uniform(0, step), rng.uniform(0, step)
            fx, fy = tx + jx, ty + jy
            g = ground[int(fy), int(fx)]
            sx, sy = int(fx * S), int(fy * S)
            if g in (ROAD, STREET, PAVER, TRACK, ICE, YARD) or near_b[sy, sx]:
                continue
            p = {SNOW: 0.025, GRASS: 0.12, FIELD: 0.015, FOREST: 0.55, CEMETERY: 0.18}.get(g, 0.02)
            if g == SNOW and near_house[sy, sx]:
                p = 0.16                                                        # садки
            if near_ice[int(fy), int(fx)]:
                p = max(p, 0.22)                                                # верби над річкою
            if rng.random() < p:
                kind = int(rng.integers(0, 3)) if g != FOREST else int(rng.choice([0, 0, 1, 2]))
                out.append([round(fx * TILE), round(fy * TILE), kind])
    return out


def ice_holes(ground):
    """Ополонка посередині кожної великої водойми (найдальша від берега точка)."""
    ice = ground == ICE
    lab, n = nd.label(ice)
    dist = nd.distance_transform_edt(ice)
    holes = []
    for k in range(1, n + 1):
        m = lab == k
        if m.sum() < 30:
            continue
        d = np.where(m, dist, 0)
        y, x = np.unravel_index(d.argmax(), d.shape)
        if d[y, x] < 2.5:
            continue
        holes.append([int(x * TILE + TILE // 2), int(y * TILE + TILE // 2)])
    return holes


def nearest(ground, x_px, y_px, ok, bmask=None):
    tx, ty = int(x_px // TILE), int(y_px // TILE)
    best = None
    for r in range(0, 60):
        for yy in range(ty - r, ty + r + 1):
            for xx in range(tx - r, tx + r + 1):
                if 0 <= xx < W and 0 <= yy < H and ground[yy, xx] in ok:
                    if bmask is not None and bmask[yy * S + S // 2, xx * S + S // 2]:
                        continue
                    dd = (xx - tx) ** 2 + (yy - ty) ** 2
                    if best is None or dd < best[0]:
                        best = (dd, xx, yy)
        if best:
            return [best[1] * TILE + TILE // 2, best[2] * TILE + TILE // 2]
    return [int(x_px), int(y_px)]


def free_spot(bmask, ground, target, half_w, up, down, ok=(SNOW, ROAD, STREET, PAVER, YARD, TRACK, GRASS)):
    """Найближча до target точка (пікселі гри), де прямокутник [x±half_w, y-up..y+down] без будівель і не на льоду."""
    k = S / TILE
    tx, ty = target
    for r in range(0, 400, 8):
        best = None
        for dy in range(-r, r + 1, 8):
            for dx in range(-r, r + 1, 8):
                if max(abs(dx), abs(dy)) != r:
                    continue
                x, y = tx + dx, ty + dy
                x0, x1 = int((x - half_w) * k), int((x + half_w) * k) + 1
                y0, y1 = int((y - up) * k), int((y + down) * k) + 1
                if x0 < 0 or y0 < 0 or x1 >= bmask.shape[1] or y1 >= bmask.shape[0]:
                    continue
                if bmask[y0:y1, x0:x1].any():
                    continue
                if ground[int(y // TILE), int(x // TILE)] not in ok:
                    continue
                d = dx * dx + dy * dy
                if best is None or d < best[0]:
                    best = (d, x, y)
        if best:
            return [int(best[1]), int(best[2])]
    return [int(tx), int(ty)]


RISE = {"house": 10, "public": 12, "school": 12, "church": 46, "shed": 4}


def _front(pts, x):
    """Передня (нижня) лінія контуру над x — як front_y у scripts/city_building.gd (абсолютні координати)."""
    xs = [q[0] for q in pts]
    x = min(max(x, min(xs) + 0.5), max(xs) - 0.5)
    best = None
    n = len(pts)
    for i in range(n):
        (ax, ay), (cx, cy) = pts[i], pts[(i + 1) % n]
        if (ax - x) * (cx - x) <= 0 and abs(cx - ax) > 1e-3:
            y = ay + (cy - ay) * (x - ax) / (cx - ax)
            best = y if best is None else max(best, y)
    return best if best is not None else max(q[1] for q in pts)


def sort_keys(blds):
    """Ключ сортування «sk» для кожної будівлі: не менший за найнижчу точку і такий, що з двох будівель,
    які перекриваються на екрані, передня (чия стіна ближче до камери) малюється пізніше."""
    info = []
    for b in blds:
        pts = [(b["p"][i], b["p"][i + 1]) for i in range(0, len(b["p"]), 2)]
        xs = [q[0] for q in pts]; ys = [q[1] for q in pts]
        top = min(ys) - b["h"] - RISE.get(b["k"], 0)
        info.append((pts, min(xs), max(xs), top, max(ys)))
    grid = {}
    G = 256
    for i, (_, x0, x1, t, y1) in enumerate(info):
        for gx in range(int(x0 // G), int(x1 // G) + 1):
            for gy in range(int(t // G), int(y1 // G) + 1):
                grid.setdefault((gx, gy), []).append(i)
    succ = [set() for _ in blds]
    seen = set()
    for cell in grid.values():
        for a in cell:
            for b in cell:
                if a >= b or (a, b) in seen:
                    continue
                seen.add((a, b))
                pa, ax0, ax1, at, ay1 = info[a]
                pb, bx0, bx1, bt, by1 = info[b]
                lo, hi = max(ax0, bx0), min(ax1, bx1)
                if hi - lo < 2 or at > by1 or bt > ay1:
                    continue
                d = sum(_front(pa, lo + (hi - lo) * k / 4) - _front(pb, lo + (hi - lo) * k / 4) for k in range(5))
                if d > 0:
                    succ[b].add(a)     # a спереду — малюється після b
                elif d < 0:
                    succ[a].add(b)
    indeg = [0] * len(blds)
    for i in range(len(blds)):
        for j in succ[i]:
            indeg[j] += 1
    import heapq
    heap = [(info[i][4], i) for i in range(len(blds)) if indeg[i] == 0]
    heapq.heapify(heap)
    order, done = [], [False] * len(blds)
    while len(order) < len(blds):
        if not heap:                                   # цикл — розриваємо найнижчою будівлею
            i = min((k for k in range(len(blds)) if not done[k]), key=lambda k: info[k][4])
            heap.append((info[i][4], i))
        _, i = heapq.heappop(heap)
        if done[i]:
            continue
        done[i] = True
        order.append(i)
        for j in succ[i]:
            indeg[j] -= 1
            if indeg[j] == 0 and not done[j]:
                heapq.heappush(heap, (info[j][4], j))
    sk = [info[i][4] for i in range(len(blds))]
    pred = [[] for _ in blds]
    for i in range(len(blds)):
        for j in succ[i]:
            pred[j].append(i)
    for i in order:
        for p in pred[i]:
            sk[i] = max(sk[i], sk[p] + 1)
    for b, k in zip(blds, sk):
        b["sk"] = round(k, 1)
    return sum(1 for b in blds if b["sk"] > max(b["p"][1::2]) + 0.01)


def short_name(n):
    for a, b in (("вулиця ", "вул. "), (" вулиця", ""), ("провулок ", "пров. "), (" провулок", " пров.")):
        if a in n:
            n = n.replace(a, b)
            if b == "" and not n.startswith("вул."):
                n = "вул. " + n
            break
    return n


def streets(ways):
    """Назви вулиць: список назв, карта «найближча вулиця» (тайли) і підписи вздовж вулиць."""
    names, idx = [], {}
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    labels = []
    named = [(pts, tags) for pts, tags in ways.values() if "highway" in tags and tags.get("name") and len(pts) >= 2
             and tags["highway"] in ROAD_W]
    named.sort(key=lambda w: ROAD_W[w[1]["highway"]][0])       # ширші — поверх
    for pts, tags in named:
        nm = short_name(tags["name"])
        if nm not in idx:
            idx[nm] = len(names) + 1
            names.append(nm)
        wm = ROAD_W[tags["highway"]][0]
        tp = [(to_m(*p)[0] / M_PER_TILE, to_m(*p)[1] / M_PER_TILE) for p in pts]
        d.line(tp, fill=idx[nm], width=max(3, int(wm / M_PER_TILE) + 4))
    # підписи: по одному на кожні ~700 px довжини вулиці, у середині відрізка
    total = {}
    for pts, tags in named:
        nm = short_name(tags["name"])
        px = [to_px(*p) for p in pts]
        segs = list(zip(px, px[1:]))
        run = total.get(nm, 350.0)
        for (x0, y0), (x1, y1) in segs:
            ln = math.hypot(x1 - x0, y1 - y0)
            if ln < 1:
                continue
            while run <= ln:
                t = run / ln
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                if 0 < x < W * TILE and 0 < y < H * TILE:
                    labels.append([round(x), round(y), idx[nm] - 1])
                run += 700.0
            run -= ln
        total[nm] = run
    return names, np.asarray(img), labels


MINI = {SNOW: (236, 240, 246), ROAD: (120, 124, 136), STREET: (176, 180, 192), PAVER: (196, 186, 170),
        TRACK: (190, 170, 140), ICE: (120, 170, 220), FIELD: (226, 222, 206), GRASS: (206, 226, 206),
        FOREST: (150, 190, 150), YARD: (200, 200, 206), CEMETERY: (214, 206, 222)}


def minimap(ground, blds, k=2):
    """Мінімапа: 1 піксель = k тайлів, будівлі — темним."""
    h, w = H // k, W // k
    g = ground[:h * k, :w * k].reshape(h, k, w, k)[:, 0, :, 0]
    pal = np.zeros((11, 3), np.uint8)
    for t, c in MINI.items():
        pal[t] = c
    img = Image.fromarray(pal[g])
    d = ImageDraw.Draw(img)
    for b in blds:
        pts = [(b["p"][i] / TILE / k, b["p"][i + 1] / TILE / k) for i in range(0, len(b["p"]), 2)]
        d.polygon(pts, fill=(150, 96, 84))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    node_tags, ways, rels = load()
    ground, fine = rasterize(ways, rels)
    blds = buildings(ways, node_tags)
    n_osm = len(blds)
    hall_ll = next(ll for ll, t in node_tags if t.get("amenity") == "townhall")
    hx, hy = to_px(*hall_ll)
    plaza = (hx + 20, hy + 70)
    n_ms = add_ms_buildings(blds, ground, plaza)
    print("будівель з OSM %d, додано з Microsoft Building Footprints %d" % (n_osm, n_ms))
    bmask = building_mask(blds)
    # центральна площа: мощений майданчик перед ратушею (в OSM для Заставни не позначений)
    yy, xx = np.mgrid[0:H * S, 0:W * S]
    k = S / TILE
    in_plaza = ((xx - plaza[0] * k) / (PLAZA[0] * k)) ** 2 + ((yy - plaza[1] * k) / (PLAZA[1] * k)) ** 2 <= 1.0
    in_plaza &= ~bmask & (fine != ICE)
    fine[in_plaza] = PAVER
    blocks = in_plaza.reshape(H, S, W, S).sum(axis=(1, 3))
    ground[blocks >= S * S // 2] = PAVER
    Image.fromarray(fine.astype(np.uint8), "L").save(os.path.join(OUT, "map.png"))
    tr = trees(ground, bmask)
    holes = ice_holes(ground)
    post_ll = next(ll for ll, t in node_tags if t.get("amenity") == "post_office")
    post = nearest(ground, *to_px(*post_ll), (PAVER, STREET, ROAD, SNOW, YARD), bmask)
    hall = nearest(ground, *to_px(*hall_ll), (PAVER, STREET, SNOW, YARD), bmask)
    bm = nd.binary_dilation(bmask, iterations=2)
    post = free_spot(bm, ground, post, 20, 50, 40)                       # стійка + посилки під нею
    car = free_spot(bm, ground, (post[0] + 150, post[1] + 40), 85, 70, 18)
    # усе на передній (південній) частині площі, щоб будинок не затуляв
    fx, fy = plaza[0], plaza[1] + 110
    start = free_spot(bm, ground, (fx, fy), 18, 60, 12)
    xmas = free_spot(bm, ground, (fx + 70, fy - 30), 20, 110, 12)
    npc = free_spot(bm, ground, (fx - 80, fy - 10), 22, 60, 12)
    snowmen = [free_spot(bm, ground, (fx + dx, fy + dy), 16, 50, 10) for dx, dy in ((-170, 40), (170, 30))]
    changed = sort_keys(blds)
    names, street_img, labels = streets(ways)
    Image.fromarray(street_img, "L").save(os.path.join(OUT, "streets.png"))
    minimap(ground, blds).save(os.path.join(OUT, "minimap.png"))
    keep_clear = [start, post, car, npc, xmas] + snowmen + holes
    tr = [t for t in tr if all((t[0] - c[0]) ** 2 + (t[1] - c[1]) ** 2 > 110 ** 2 for c in keep_clear)]
    tr = [t for t in tr if ((t[0] - plaza[0]) / (PLAZA[0] + 40)) ** 2 + ((t[1] - plaza[1]) / (PLAZA[1] + 40)) ** 2 > 1.0]
    data = {"w": W, "h": H, "tile": TILE, "m_per_tile": M_PER_TILE, "map_scale": S, "buildings": blds, "trees": tr,
            "holes": holes, "start": start, "post": post, "post_building": [round(v) for v in to_px(*post_ll)],
            "townhall": hall, "car": car, "npc": npc, "xmas": xmas, "snowmen": snowmen,
            "streets": names, "labels": labels, "minimap_k": 2}
    with open(os.path.join(OUT, "city.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("карта %dx%d тайлів (%dx%d px), будівель %d, дерев %d, ополонок %d" % (
        W, H, W * TILE, H * TILE, len(blds), len(tr), len(holes)))
    print("вулиць %d, підписів %d, будівель з піднятим ключем сортування %d" % (len(names), len(labels), changed))
    print("старт", start, "пошта", post, "ратуша", hall, "пікап", car, "Бурчун", npc)


if __name__ == "__main__":
    main()
