"""Grey pose guides for the Bone Crab's walk (see art/CREDITS.md).

Gemini kept ignoring words about leg poses in edit calls, so the two step poses are
traced over a layout guide instead: the crab's own skull shells (cut from
art/source/bone_crab.png) with every leg and claw replaced by grey guide shapes in the
new pose. Gemini repaints the grey as bone legs and claws. Writes
art/source/guide_bone_crab_step_a.png and _step_b.png.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_sheet import magenta_mask  # noqa: E402
from make_bone_crab import skull_mask  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GREY = (128, 128, 128)

# legs: root, knee, tip (source px). A = picture-left legs lifted, B = picture-right legs lifted.
FRONT_CLAWS = [((330, 410), (360, 500), (420, 560), (210, 110)), ((500, 360), (580, 410), (625, 470), (90, 160))]
BACK_CLAWS = [((920, 330), (850, 315), (790, 285), (120, 150))]
POSES = {
    "a": [
        # front crab, left lifted
        [(230, 330), (130, 240), (60, 380)], [(245, 365), (140, 300), (90, 450)],
        [(270, 395), (190, 350), (170, 500)], [(300, 410), (250, 400), (250, 520)],
        # front crab, right planted wide
        [(470, 230), (560, 170), (610, 260)], [(490, 280), (600, 250), (660, 360)],
        [(505, 330), (600, 330), (650, 420)],
        # back crab, left lifted
        [(900, 380), (790, 330), (740, 450)], [(920, 410), (830, 390), (800, 520)],
        [(960, 430), (890, 430), (880, 560)],
        # back crab, right planted
        [(1190, 290), (1280, 240), (1340, 480)], [(1180, 350), (1290, 350), (1320, 520)],
        [(1130, 425), (1110, 520), (1080, 640)], [(1080, 435), (1010, 500), (1000, 690)],
    ],
    "b": [
        # front crab, left planted wide
        [(230, 330), (120, 290), (30, 470)], [(245, 365), (130, 380), (70, 560)],
        [(270, 395), (180, 440), (170, 630)], [(300, 410), (270, 470), (265, 600)],
        # front crab, right lifted
        [(470, 230), (540, 120), (600, 170)], [(490, 280), (590, 180), (660, 250)],
        [(505, 330), (610, 280), (680, 340)],
        # back crab, left planted
        [(900, 380), (790, 410), (730, 560)], [(920, 410), (840, 460), (820, 650)],
        [(960, 430), (910, 500), (900, 640)],
        # back crab, right lifted
        [(1190, 290), (1270, 190), (1340, 330)], [(1180, 350), (1290, 290), (1350, 400)],
        [(1130, 425), (1150, 460), (1170, 560)], [(1080, 435), (1040, 450), (1020, 580)],
    ],
}


def main():
    rgb = np.array(Image.open(ROOT / "art/source/bone_crab.png").convert("RGB"))
    a = ~magenta_mask(rgb)
    img = np.dstack([rgb, np.where(a, 255, 0).astype(np.uint8)])
    skulls = np.zeros(a.shape, bool)
    for x0, x1 in ((0, 700), (700, rgb.shape[1])):
        skulls[:, x0:x1] = skull_mask(img[:, x0:x1])
    fronts = {}
    for pose, legs in POSES.items():
        im = Image.new("RGB", (rgb.shape[1], rgb.shape[0]), (255, 0, 255))
        d = ImageDraw.Draw(im)
        for root, knee, tip in legs:
            d.line([root, knee], fill=GREY, width=24)
            d.line([knee, tip], fill=GREY, width=16)
            d.ellipse((knee[0] - 12, knee[1] - 12, knee[0] + 12, knee[1] + 12), fill=GREY)
        for root, elbow, centre, (w, h) in FRONT_CLAWS + BACK_CLAWS:
            d.line([root, elbow, centre], fill=GREY, width=30)
            d.ellipse((centre[0] - w / 2, centre[1] - h / 2, centre[0] + w / 2, centre[1] + h / 2), fill=GREY)
        arr = np.array(im)
        arr[skulls] = rgb[skulls]
        Image.fromarray(arr).save(ROOT / f"art/source/guide_bone_crab_step_{pose}.png")
        print("wrote", f"art/source/guide_bone_crab_step_{pose}.png")
        fronts[pose] = arr[:, :688]
    # front view only, both steps side by side (pose A left, B right): the full-crab
    # reference made Gemini copy the rest pose, so this guide goes without it
    both = np.concatenate([fronts["a"], fronts["b"]], axis=1)
    Image.fromarray(both).save(ROOT / "art/source/guide_bone_crab_front_steps.png")
    print("wrote art/source/guide_bone_crab_front_steps.png")


if __name__ == "__main__":
    main()
