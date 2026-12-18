"""Render the radical pictures with an Apache 2.0 open-weights model through mflux.

    [MODEL=z-image-turbo|qwen-image] ~/.local/share/uv/tools/mflux/bin/python \
        scripts/radical-pictures/generate.py OUT_DIR [N ...]

z-image-turbo (Tongyi-MAI/Z-Image-Turbo, 6B, 8-bit, 9 steps) is the default: it fits in
36 GB beside Xcode. qwen-image (Qwen/Qwen-Image-2512, 20B, 4-bit, 30 steps) peaks near
29 GB and swaps on a 36 GB Mac.

Reads prompts.json next to this file, loads the model once, and writes
OUT_DIR/radical-NNN.png for each radical (all 214, or only the numbers given),
skipping any that already exist. Each radical has a fixed seed, so a rerun of
one number gives the same picture.
"""
import json
import os
import sys
import time
from pathlib import Path

from mflux.models.common.config.model_config import ModelConfig
from mflux.models.qwen.variants.txt2img.qwen_image import QwenImage
from mflux.models.z_image.variants.z_image import ZImage

STYLE = ("Clean, friendly flat vector illustration for a children's language-learning app. "
         "Soft rounded shapes, warm muted colors, subtle paper texture, a single subject centered "
         "on a plain off-white background, no text, no letters, no characters, no symbols.")
NEGATIVE = "text, letters, words, writing, chinese characters, watermark, signature, logo, frame, border"


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    only = {int(a) for a in sys.argv[2:]}
    prompts = json.loads((Path(__file__).parent / "prompts.json").read_text(encoding="utf-8"))
    todo = [p for p in prompts if (not only or p["number"] in only)
            and not (out / f"radical-{p['number']:03d}.png").exists()]
    name = os.environ.get("MODEL", "z-image-turbo")
    if name == "qwen-image":
        model = QwenImage(model_config=ModelConfig.from_name(name), quantize=4)
        opts = dict(negative_prompt=NEGATIVE, num_inference_steps=30, guidance=4.0)
    else:
        model = ZImage(model_config=ModelConfig.from_name(name), quantize=8)
        opts = dict(num_inference_steps=9)
    for p in todo:
        t = time.time()
        img = model.generate_image(seed=1000 + p["number"], prompt=f"{p['prompt']} {STYLE}",
                                   width=768, height=768, **opts)
        img.save(path=out / f"radical-{p['number']:03d}.png")
        print(f"{p['number']:3d} {p['char']} {p['subject']}: {time.time() - t:.0f}s", flush=True)


if __name__ == "__main__":
    main()
