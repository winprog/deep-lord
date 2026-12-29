#!/usr/bin/env python3
"""Generate DK-style territory floor (2x2 mud tiles + ruby center) and brick wall texture."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RNG = np.random.default_rng(20261228)
OUT_DIR = "/home/renxuelei/code/project/how-to-make-a-game/deep-lord/src/assets/textures"


def _mottled_base(size, base, amp):
    h, w = size
    arr = np.zeros((h, w, 3), np.float32)
    arr[:] = base
    arr += RNG.normal(0, amp * 0.5, (h, w, 1))
    # 低频噪斑:先在 128x128 上生成,镜像拼接成 2x 周期再放大——
    # 镜像拼接保证噪斑在四边【闭合】(边缘连续),平铺后纹路不跳格。
    low = RNG.normal(0, amp, (128, 128, 1))
    low_tile = np.concatenate([low, low[::-1]], axis=0)          # 上下镜像闭合
    low_tile = np.concatenate([low_tile, low_tile[:, ::-1]], axis=1)  # 左右镜像闭合
    low01 = (low_tile - low_tile.min()) / (low_tile.max() - low_tile.min() + 1e-9)
    low_img = Image.fromarray((low01 * 255).astype(np.uint8).repeat(3, 2))
    low_img = low_img.resize((w, h), Image.BILINEAR)
    arr += (np.asarray(low_img, np.float32) / 255.0 - 0.5) * amp * 2.0
    return arr


def make_territory_floor(path):
    H = W = 1024
    CLAY = np.array([118.0, 92.0, 73.0])
    GROUT = np.array([40.0, 31.0, 25.0]) * 0.72
    LIP = np.array([172.0, 142.0, 116.0])
    arr = _mottled_base((H, W), CLAY, 16.0)
    arr = np.clip(arr, 0, 255)

    def blend(a, x0, x1, y0, y1, color, k):
        seg = a[y0:y1, x0:x1]
        a[y0:y1, x0:x1] = seg * (1.0 - k) + color * k

    # 单张图 = 一块完整地板砖:中央细十字缝把砖面分成 2×2 泥砖。
    # 缝只做"板面质感",不切开地板视觉;红宝石才是整块板的焦点。
    # 四边【不】画缝——每格重复采样时,相邻砖在格线上自然连续,
    # 整片领地拼出来是连续无缝的 2×2 泥板阵列,红宝石每格居中一颗。
    blend(arr, 508, 516, 0, H, GROUT, 0.9)     # 中央竖缝(细)
    blend(arr, 0, W, 508, 516, GROUT, 0.9)     # 中央横缝
    blend(arr, 504, 508, 0, H, LIP, 0.35)      # 缝两侧亮边
    blend(arr, 516, 520, 0, H, LIP, 0.3)
    blend(arr, 0, W, 504, 508, LIP, 0.35)
    blend(arr, 0, W, 516, 520, LIP, 0.3)

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    draw_gem(d, (512, 512))
    img = img.convert("RGB")
    img.save(path)
    print("OK", path, img.size)


def draw_gem(d, center):
    cx, cy = center
    # 中央宝石=一块地板的焦点底座低调贴地,红宝石本体明显但仍是"一粒宝石"。
    d.ellipse([cx - 52, cy - 52, cx + 52, cy + 52], fill=(92, 70, 44))
    d.ellipse([cx - 46, cy - 46, cx + 46, cy + 46], fill=(160, 124, 76))
    n = 8
    r0, r1 = 30.0, 46.0
    outer = [octagon_pt(cx, cy, r1, i, n) for i in range(n)]
    inner = [octagon_pt(cx, cy, r0, i, n) for i in range(n)]
    d.polygon(outer, fill=(150, 16, 22))
    d.polygon([outer[0], outer[1], inner[1], inner[0]], fill=(216, 62, 56))
    d.polygon([outer[1], outer[2], inner[2], inner[1]], fill=(234, 104, 84))
    d.polygon([outer[7], outer[0], inner[0], inner[7]], fill=(186, 44, 46))
    d.polygon([inner[0], inner[1], (cx, cy)], fill=(248, 160, 128))
    d.polygon([inner[1], inner[2], (cx, cy)], fill=(186, 66, 60))
    d.polygon([inner[7], inner[0], (cx, cy)], fill=(160, 32, 40))
    d.ellipse([cx - 12, cy - 14, cx + 4, cy - 4], fill=(255, 236, 216))
    d.ellipse([cx - 4, cy - 5, cx + 4, cy + 2], fill=(255, 252, 244))


def octagon_pt(cx, cy, r, i, n):
    import math
    ang = math.pi / 2 + i * 2 * math.pi / n + math.pi / n
    return (cx + r * math.cos(ang), cy + r * math.sin(ang))


def make_brick_wall(path):
    """老红粘土砖墙:暖红砖 + 随机岁月痕迹(斑驳风化/缺角/裂纹/苔渍)。"""
    H = W = 1024
    rows = 12          # 层数=世界尺度:整墙约 1 单位高,12 层砖 ≈ 每层 80mm
    bh = H / rows
    bw = W / 4
    mortar_thick = 7    # 窄灰缝:老墙抹灰细,接缝窄而不直
    MOR = np.array([48.0, 39.0, 32.0])   # 灰缝:暖暗灰,略去饱和(旧抹灰发暗)
    arr = np.zeros((H, W, 3), np.float32)

    def brick_color():
        # 老红粘土砖:暖红棕主调,每砖烧制有色差
        base = np.array([172.0, 100.0, 74.0])
        return np.clip(base + RNG.normal([10, 7, 5], [14, 9, 7]), 60, 255)

    def draw_brick(x, y, w, h, base, row_shift):
        b = np.zeros((h, w, 3), np.float32)
        b[:] = base
        # 细腻粘土颗粒:高频细噪,强度小,砖面仍平整
        b += RNG.normal(0, 4.0, (h, w, 1))
        # 极轻的横向粘土层理(同一砖内的微弱明暗起伏,幅度±4)
        rows_lo = max(2, h // 4)
        r0 = RNG.normal(0, 1.0, (rows_lo,))
        layer = np.interp(np.linspace(0, rows_lo - 1, h), np.arange(rows_lo), r0)
        b += np.abs(layer)[:, None, None] * float(RNG.uniform(-4, 4))
        # 零星杂点:每砖 1~3 个细小瑕疵(针孔/砂粒),不做大面积斑
        for _ in range(RNG.integers(1, 4)):
            px, py = int(RNG.uniform(0.1, 0.9) * w), int(RNG.uniform(0.1, 0.9) * h)
            rr = RNG.uniform(1.2, 3.2)
            yy, xx = np.mgrid[0:h, 0:w]
            mask = (xx - px) ** 2 + (yy - py) ** 2 < rr * rr
            spot = RNG.normal(0, 9)
            b[mask] = b[mask] + spot
        # 棱线:极轻,只让砖沿微鼓
        b[:1, :] = b[:1, :] * 1.05
        b[-1:, :] = b[-1:, :] * 0.9
        b[:, :1] = b[:, :1] * 0.95
        b[:, -1:] = b[:, -1:] * 0.95
        # 轻微缺角:概率低、尺寸小(近角透灰缝)
        if RNG.random() < 0.35:
            corner = RNG.integers(0, 4)
            rad = RNG.uniform(min(3.0, h * 0.15), h * 0.35)
            cx = w - max(1, int(rad)) if corner != 0 else max(0, int(rad))
            cy = max(0, int(rad)) if corner in (0, 1) else h - max(1, int(rad))
            yy, xx = np.mgrid[0:h, 0:w]
            mask = (xx - cx) ** 2 + (yy - cy) ** 2 < rad * rad
            b[mask] = b[mask] * 0.4 + MOR * 0.6
        # 零星裂纹:少,细,从顶往下 1 条
        if RNG.random() < 0.2:
            cx = int(RNG.uniform(0.3, 0.7) * w)
            yy, xx = np.mgrid[0:h, 0:w]
            mask = (xx - cx) ** 2 < 1.0 ** 2
            mask &= (yy < int(h * RNG.uniform(0.3, 0.8)))
            b[mask] = b[mask] * 0.55 + MOR * 0.45
        # 苔渍:少、暗,贴近灰缝感更真实(1/6 砖)
        if RNG.random() < 0.16:
            sx, sy = int(RNG.uniform(0.05, 0.95) * w), int(RNG.uniform(0.05, 0.95) * h)
            rr = RNG.uniform(h * 0.2, h * 0.7)
            yy, xx = np.mgrid[0:h, 0:w]
            mask = (xx - sx) ** 2 + (yy - sy) ** 2 < rr * rr
            b[mask] = b[mask] * 0.7 + np.array([88.0, 90.0, 66.0]) * 0.3
        arr[y:y + h, x:x + w] = b

    arr[:] = MOR
    for r in range(rows):
        off = 0 if r % 2 == 0 else int(bw / 2)
        y = int(r * bh) + mortar_thick // 2
        h = int(bh - mortar_thick)
        # 每列独立微抖,让竖缝自然弯曲;越界时夹紧+缩宽,绝不丢砖
        col_jit = [int(RNG.uniform(-2, 3)) for _ in range(6)]
        for c in range(6):
            x0 = int(c * bw + off)
            if x0 >= W - mortar_thick:
                continue
            x = max(x0 + col_jit[c], mortar_thick // 2)
            w_block = min(int(bw) - mortar_thick, W - mortar_thick - x)
            if w_block <= mortar_thick:
                continue
            draw_brick(x + mortar_thick // 2, y, w_block, h, brick_color(), col_jit[c])
    # 全图一层极细噪 + 轻微模糊,磨掉程序化的呆板感
    arr += RNG.normal(0, 1.5, (H, W, 1))
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    img = img.convert("RGB")
    img.save(path)
    print("OK", path, img.size)


def make_territory_glow(path):
    """黑底,仅小宝石区域亮红光,供 emission_texture 用(1px 扩散)。
    范围与 draw_gem 实际宝石对齐(r1=26),不再照亮底座大圆盘。"""
    H = W = 1024
    img = Image.new("L", (H, W), 0)
    d = ImageDraw.Draw(img)
    cx, cy = 512, 512
    n = 8
    r0, r1 = 12.0, 26.0
    outer = [octagon_pt(cx, cy, r1, i, n) for i in range(n)]
    d.polygon(outer, fill=255)
    d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=255)
    img = img.filter(ImageFilter.GaussianBlur(1.0))
    img = img.convert("L")
    img.save(path)
    print("OK", path, img.size)


def draw_wall_torch(d, cx, top_y):
    """在砖墙纹理的某个立面子区画一束壁挂火把:
    火焰中心(cx, top_y+150),火焰在子区 2/3 高度(自顶 171px)附近,
    下方挂一个短柄。四立面共用同一画法。"""
    import math
    # 铁托座:火焰底下的横向小托
    d.rounded_rectangle([cx - 26, top_y + 196, cx + 26, top_y + 210], 6, fill=(58, 46, 38))
    d.rounded_rectangle([cx - 20, top_y + 210, cx + 20, top_y + 226], 4, fill=(82, 66, 54))
    # 短柄(斜插感弱化,垂直即可)
    d.rounded_rectangle([cx - 8, top_y + 226, cx + 8, top_y + 300], 4, fill=(110, 78, 48))
    d.rounded_rectangle([cx - 8, top_y + 280, cx + 8, top_y + 312], 4, fill=(74, 52, 32))
    # 外焰:泪滴形
    d.polygon([(cx - 55, top_y + 180), (cx, top_y - 8), (cx + 55, top_y + 180)], fill=(255, 118, 38))
    d.polygon([(cx - 44, top_y + 178), (cx, top_y + 30), (cx + 44, top_y + 178)], fill=(255, 176, 58))
    d.polygon([(cx - 30, top_y + 172), (cx, top_y + 62), (cx + 30, top_y + 172)], fill=(255, 226, 120))
    d.ellipse([cx - 12, top_y + 92, cx + 12, top_y + 160], fill=(255, 248, 214))
    d.ellipse([cx - 6, top_y + 104, cx + 6, top_y + 148], fill=(255, 255, 244))


def make_brick_torch(base_path, path):
    """在墙砖纹理四个立面子区各画一束壁挂火把,
    生成"带火把砖墙"供挂火把的临朝土块使用。"""
    img = Image.open(base_path).convert("RGB")
    d = ImageDraw.Draw(img)
    # BoxMesh 四立面子区都在纹理上(0..1024 坐标系):
    faces = [
        (0, 341, 0, 512),     # +Z 前立面
        (341, 683, 0, 512),   # +X 右立面
        (683, 1024, 0, 512),  # -Z 后立面
        (0, 341, 512, 1024),  # -X 左立面
    ]
    for (x0, x1, y0, y1) in faces:
        cx = (x0 + x1) // 2
        top_y = y0 + 40          # 子区顶部(V=0)对应墙面顶,往下画
        draw_wall_torch(d, cx, top_y)
    img = img.convert("RGB")
    img.save(path)
    print("OK", path, img.size)


def audit_manifest() -> None:
    """台账自检:对照 assets_manifest.json,报告"无户口图"与"断产图"。
    约束规则:每张 in 纹理必须有登记;登记的纹理文件必须存在。"""
    import json, pathlib, typing
    here = pathlib.Path(__file__).parent
    manifest = json.loads((here / "assets_manifest.json").read_text("utf-8"))
    tex_dir = pathlib.Path(OUT_DIR)
    declared = {item["文件"] for group in ("墙体", "地板") for item in manifest[group]}
    on_disk = {p.name for p in tex_dir.glob("*.png")}
    no_decl = on_disk - declared
    no_file = declared - on_disk
    status = "PASS"
    if no_decl:
        status = "WARN"
        print("[台账] 未登记的野图:", sorted(no_decl))
    if no_file:
        status = "FAIL"
        print("[台账] 登记了但没生成:", sorted(no_file))
    print(f"[台账] 盘点 {len(on_disk)} 张图 / 台账 {len(declared)} 项 → {status}")


make_territory_floor(OUT_DIR + "/floor_territory.png")
make_territory_glow(OUT_DIR + "/floor_territory_glow.png")
make_brick_wall(OUT_DIR + "/wall_brick.png")
make_brick_torch(OUT_DIR + "/wall_brick.png", OUT_DIR + "/wall_brick_torch.png")
audit_manifest()