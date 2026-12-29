#!/usr/bin/env python3
"""Generate DK-style green glowing magic stone floor tile via ComfyUI + mirror seamless."""
import sys, os, shutil
sys.path.insert(0, "/home/renxuelei/code/project/installations/comfyui-mcp")
import comfyui_mcp_server as srv

OUT = "/home/renxuelei/code/project/how-to-make-a-game/deep-lord/src/assets/textures/floor_paved.png"

def seamless_mirror(src: str, dst: str) -> None:
    from PIL import Image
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

prompt = (
    "seamless tileable top-down view of ancient dark stone floor tiles in a dungeon, "
    "glowing green magical rune lines between the tiles, carved worn rocky floor bricks, "
    "subtle green magic glow, dark fantasy game texture, dim low contrast, no object, "
    "no shadow, no text, no border, flat orthographic game asset"
)
negative = (
    "wood, planks, bright daylight, colorful, characters, animals, plants, "
    "water, rust, frame, border, text, watermark, high contrast"
)

resp = srv.generate_image(
    prompt=prompt,
    negative_prompt=negative,
    width=1024,
    height=1024,
    steps=24,
    cfg=6.5,
    seed=20261228,
)
print("PROMPT_ID", resp["prompt_id"])
images = resp["images"]
print("OUTPUTS", images)
if not images:
    print("NO_OUTPUT")
    sys.exit(1)
img_info = images[0]
src = os.path.join(srv.DEFAULT_OUTPUT_DIR, img_info.get("subfolder", ""), img_info["filename"])
print("SRC", src)
tmp = "/tmp/pave_raw.png"
shutil.copy(src, tmp)
seamless_mirror(tmp, OUT)
print("DONE", OUT)