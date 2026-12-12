"""Make ONE Gemini image (normally a whole sheet of assets) and log what it cost.

Rules this script enforces (copied from the main game, What the Bog Brings):
- Cheap model by default (Gemini 3.1 Flash Image, 1K). Pro only with --model pro.
- Reference images are shrunk to 768 px before sending, so input stays small.
- Without --yes it only prints the request and the estimated price (a dry run).
- Every real call is appended to art/ART_LOG.md, success or not.
- The raft is the style seed for ALL art (owner, 2026-12-06, carried over from the main game): unless the job says
  "style": "none", the raft picture is sent as the first reference and STYLE_TEXT is
  put in front of the prompt, so a job's prompt only has to say WHAT to draw.

Usage (from the project root):
  python tools/art/gemini_art.py JOB.json            # dry run: shows prompt, refs, price
  python tools/art/gemini_art.py JOB.json --yes      # really calls Gemini

JOB.json:
  {
    "name": "marsh_props",                 # output: art/source/marsh_props.png
    "prompt": "A sheet of ... on a flat magenta (#FF00FF) background ...",
    "refs": ["art/source/designer/Designer.png"],           # optional, at most 2
    "aspect": "1:1",                       # optional
    "model": "flash",                      # optional: draft | flash | pro
    "style": "raft",                       # optional: "raft" (default) | "none" (UI, portraits)
    "ref_max": 1280                        # optional: send refs this big (default 768), for redrawing a picture in place
  }
Needs GEMINI_API_KEY in the environment (Claude's cloud sessions send a dummy key;
the proxy adds the real one).
"""
import base64, datetime, io, json, os, sys, urllib.request
from pathlib import Path
from PIL import Image

MODELS = {  # name -> (model id, approx. USD per 1K image, Dec 2026 list price)
    "draft": ("gemini-2.5-flash-image", 0.039),
    "flash": ("gemini-3.1-flash-image", 0.067),
    "pro":   ("gemini-3-pro-image", 0.134),
}
ROOT = Path(__file__).resolve().parents[2]  # tools/art/ -> project root
LOG = ROOT / "art" / "ART_LOG.md"
REF_MAX = 768
STYLE_REF = "art/source/ref_scrap_raft.png"
STYLE_TEXT = ("Pixel-art game sprite sheet for a grim, gloomy swamp game, drawn in EXACTLY the art style of the "
              "reference log raft (first reference image): crisp chunky hand-placed pixels, bold dark brown-black "
              "outlines around every shape, clear light from the upper left with bright warm highlights on top edges "
              "and deep shadow underneath, visible wood grain, rope lashings and small worn details, warm muted "
              "browns with mossy greens. Same 3/4 isometric diagonal camera angle as the raft (2:1 isometric). "
              "Same level of detail and the same pixel size as the raft everywhere. Every object separate on a "
              "perfectly flat solid magenta (#FF00FF) background with WIDE empty magenta gaps so nothing touches. "
              "No text, no drop shadows, no glow halos, no water surface.\n\n")


def ref_part(path, ref_max=REF_MAX):
    im = Image.open(ROOT / path).convert("RGB")
    im.thumbnail((ref_max, ref_max))
    buf = io.BytesIO(); im.save(buf, "JPEG", quality=85)
    return {"inline_data": {"mime_type": "image/jpeg", "data": base64.b64encode(buf.getvalue()).decode()}}


def log(job, model_id, price, result):
    if not LOG.exists():
        LOG.write_text("# Gemini call log\n\nOne line per call. Budget and rules: TRACKER.md.\n\n"
                       "| Date | Name | Model | Approx. USD | Result |\n|---|---|---|---|---|\n")
    with LOG.open("a") as f:
        f.write(f"| {datetime.date.today()} | {job['name']} | {model_id} | {price:.3f} | {result} |\n")


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    job = json.loads(Path(sys.argv[1]).read_text())
    model_id, price = MODELS[job.get("model", "flash")]
    refs = job.get("refs", [])
    prompt = job["prompt"]
    if job.get("style", "raft") == "raft":
        refs = [STYLE_REF] + [r for r in refs if r != STYLE_REF]
        prompt = STYLE_TEXT + prompt
    refs = refs[:2]
    print(f"{job['name']}: {model_id}, ~${price:.3f}, refs {refs}\n{prompt}")
    if "--yes" not in sys.argv:
        print("\nDry run. Add --yes to spend the call.")
        return
    body = {"contents": [{"parts": [ref_part(r, int(job.get("ref_max", REF_MAX))) for r in refs] + [{"text": prompt}]}],
            "generationConfig": {"responseModalities": ["IMAGE"],
                                 "imageConfig": {"aspectRatio": job.get("aspect", "1:1")}}}
    key = os.environ.get("GEMINI_API_KEY", "dummy")
    req = urllib.request.Request(
        f"https://generativelanguage.googleapis.com/v1beta/models/{model_id}:generateContent",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "x-goog-api-key": key})
    try:
        d = json.load(urllib.request.urlopen(req, timeout=280))
    except Exception as e:
        log(job, model_id, price, f"error: {e}"[:80]); raise
    for c in d.get("candidates", []):
        for p in c.get("content", {}).get("parts", []):
            if "inlineData" in p:
                out = ROOT / "art" / "source" / f"{job['name']}.png"
                out.parent.mkdir(parents=True, exist_ok=True)
                Image.open(io.BytesIO(base64.b64decode(p["inlineData"]["data"]))).save(out)
                log(job, model_id, price, f"ok, {out.relative_to(ROOT)}")
                print("saved", out); return
    log(job, model_id, price, "no image returned")
    sys.exit("No image returned: " + json.dumps(d)[:300])


if __name__ == "__main__":
    main()
