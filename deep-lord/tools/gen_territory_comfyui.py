#!/usr/bin/env python3
"""Regenerate territory floor via local ComfyUI: seamless dark stone brick + centered ruby gem.
Reuses draw_gem from gen_textures.py for the gem. Needs ComfyUI on 127.0.0.1:8188.
Usage: py -3 tools/gen_territory_comfyui.py
"""
import json, os, time, urllib.request, pathlib
from PIL import Image

API = "http://127.0.0.1:8188"
HERE = pathlib.Path(__file__).resolve().parent
TEX = HERE.parent / "src" / "assets" / "textures"
OUT = TEX / "floor_territory.png"
GLOW = TEX / "floor_territory_glow.png"
TMP = pathlib.Path(os.environ.get("TEMP", "/tmp")) / "territory_raw.png"
SEED = 20261229

PROMPT = (
    "seamless tileable top-down view of ancient dark stone brick floor tiles in a dungeon, "
    "worn carved rocky stone bricks with subtle cracks and moss tint, thin dark mortar lines, "
    "dark fantasy game texture, dim low contrast, flat orthographic game asset, "
    "no gem, no object, no shadow, no text, no border"
)
NEG = (
    "wood, planks, bright daylight, colorful, grass, characters, animals, plants, "
    "rust, frame, border, text, watermark, high contrast, glossy, gem, ruby"
)

WORKFLOW = {
    "4": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "v1-5-pruned-emaonly.safetensors"}},
    "5": {"class_type": "EmptyLatentImage", "inputs": {"width": 1024, "height": 1024, "batch_size": 1}},
    "6": {"class_type": "CLIPTextEncode", "inputs": {"text": PROMPT, "clip": ["4", 1]}},
    "7": {"class_type": "CLIPTextEncode", "inputs": {"text": NEG, "clip": ["4", 1]}},
    "3": {"class_type": "KSampler", "inputs": {
        "seed": SEED, "steps": 24, "cfg": 6.5,
        "sampler_name": "euler", "scheduler": "normal", "denoise": 1.0,
        "model": ["4", 0], "positive": ["6", 0], "negative": ["7", 0], "latent_image": ["5", 0]}},
    "8": {"class_type": "VAEDecode", "inputs": {"samples": ["3", 0], "vae": ["4", 2]}},
    "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": "deep_lord_territory", "images": ["8", 0]}},
}


def _get(path):
    req = urllib.request.Request(API + path)
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def _post(path, payload):
    req = urllib.request.Request(
        API + path, data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def poll_history(prompt_id, timeout=240):
    t0 = time.time()
    while time.time() - t0 < timeout:
        node = _get("/history/" + prompt_id).get(prompt_id, {})
        outputs = node.get("outputs", {})
        for nid, out in outputs.items():
            if "images" in out:
                return out["images"][0]
        if node.get("status", {}).get("status_str") in ("error",):
            status = node.get("status").get("messages", [])
            raise RuntimeError("ComfyUI error: %s" % (status,))
        time.sleep(2)
    raise RuntimeError("timeout waiting for prompt " + prompt_id)


def _download(url, dst):
    with urllib.request.urlopen(url, timeout=60) as r, open(dst, "wb") as f:
        f.write(r.read())
    print("DOWNLOADED", dst)


def seamless_mirror(src, dst):
    img = Image.open(src).convert("RGB")
    w, h = img.size
    full = Image.new("RGB", (w * 2, h * 2))
    full.paste(img, (0, 0))
    full.paste(img.transpose(Image.FLIP_LEFT_RIGHT), (w, 0))
    full.paste(img.transpose(Image.FLIP_TOP_BOTTOM), (0, h))
    full.paste(img.transpose(Image.ROTATE_180), (w, h))
    c = full.crop((w // 2, h // 2, w // 2 + w, h // 2 + h))
    c.save(dst)
    print("SEAMLESS_OK", dst, c.size)


def draw_gem_onto(path):
    """Reuse gen_textures.py's draw_gem (ruby at center -> non-seamless focal asset)."""
    src = (HERE / "gen_textures.py").read_text(encoding="utf-8")
    keep, in_func = [], False
    for ln in src.splitlines():
        if ln.startswith("make_") or ln.startswith("audit_"):
            continue
        keep.append(ln)
    ns = {"__file__": str(HERE / "gen_textures.py")}
    exec(compile("\n".join(keep), "gen_textures_headless", "exec"), ns)
    img = Image.open(path).convert("RGB")
    from PIL import ImageDraw
    d = ImageDraw.Draw(img)
    ns["draw_gem"](d, (512, 512))
    img = img.convert("RGB")
    img.save(path)
    img_g = Image.new("L", (1024, 1024), 0)
    dg = ImageDraw.Draw(img_g)
    import math
    cx, cy = 512, 512
    n = 8
    r0, r1 = 12.0, 26.0
    ns_oct = ns
    outer = [ns_oct["octagon_pt"](cx, cy, r1, i, n) for i in range(n)]
    dg.polygon(outer, fill=255)
    dg.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=255)
    img_g = img_g.filter(PIL_ImageFilter())
    img_g.save(GLOW)
    print("GEM_DRAWN", path)


def PIL_ImageFilter():
    from PIL import ImageFilter
    return ImageFilter.GaussianBlur(1.0)


def main():
    resp = _post("/prompt", {"prompt": WORKFLOW})
    pid = resp.get("prompt_id")
    print("PROMPT_ID", pid)
    img_info = poll_history(pid)
    sub, fn = img_info.get("subfolder", ""), img_info["filename"]
    url = API + "/view?filename=" + fn + (("&subfolder=" + sub) if sub else "")
    _download(url, TMP)
    seamless_mirror(TMP, OUT)
    draw_gem_onto(OUT)
    print("DONE", OUT)


if __name__ == "__main__":
    main()