#!/usr/bin/env python3
"""Generate seamless old red clay brick wall via local ComfyUI HTTP API + mirror seamless.
Replaces wall_brick.png / wall_brick_torch.png with an AI-generation brick wall.
Usage: py -3 tools/gen_brick_comfyui.py   (needs ComfyUI listening on 127.0.0.1:8188)
"""
import json, os, sys, time, urllib.request, pathlib
from PIL import Image

API = "http://127.0.0.1:8188"
HERE = pathlib.Path(__file__).resolve().parent
TEX = HERE.parent / "src" / "assets" / "textures"
OUT = TEX / "wall_brick.png"
OUT_TORCH = TEX / "wall_brick_torch.png"
TMP = pathlib.Path(os.environ.get("TEMP", "/tmp")) / "brick_raw.png"
SEED = 20261229

PROMPT = (
    "seamless tileable old red clay brick wall texture, warm reddish-brown fired clay bricks, "
    "subtle clay grain on brick faces, weathered aged bricks with small chips and mottling, "
    "thin dark mortar lines, dim dungeon lighting, dark fantasy game texture, flat orthographic, "
    "even illumination, no object, no shadow, no text, no border"
)
NEG = (
    "wood, planks, bright daylight, colorful, characters, animals, plants, water, rust, "
    "frame, border, text, watermark, high contrast, glossy"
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
    "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": "deep_lord_brick_wall", "images": ["8", 0]}},
}


def _post(path, payload):
    req = urllib.request.Request(
        API + path, data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode())


def _get(path):
    req = urllib.request.Request(API + path)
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


def draw_torch_overlay():
    """Reuse gen_textures.py's torch drawing onto the new AI brick base."""
    src = (HERE / "gen_textures.py").read_text(encoding="utf-8")
    keep, in_func = [], False
    for ln in src.splitlines():
        if ln.startswith("make_") or ln.startswith("audit_"):
            continue  # skip top-level generation calls
        keep.append(ln)
    ns = {"__file__": str(HERE / "gen_textures.py")}
    exec(compile("\n".join(keep), "gen_textures_headless", "exec"), ns)
    ns["make_brick_torch"](str(OUT), str(OUT_TORCH))


def main():
    resp = _post("/prompt", {"prompt": WORKFLOW})
    pid = resp.get("prompt_id")
    print("PROMPT_ID", pid)
    img_info = poll_history(pid)
    sub, fn = img_info.get("subfolder", ""), img_info["filename"]
    url = API + "/view?filename=" + fn + (("&subfolder=" + sub) if sub else "")
    _download(url, TMP)
    seamless_mirror(TMP, OUT)
    draw_torch_overlay()
    print("DONE", OUT, "AND", OUT_TORCH)


if __name__ == "__main__":
    main()