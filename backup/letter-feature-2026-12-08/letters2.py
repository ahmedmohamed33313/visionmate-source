"""Arabic handwritten letter recognition - single letter from a phone photo.

Same network as the first version (the 291k-parameter CNN trained on the
Arabic Handwritten Characters Dataset, weights in vision/data/ahcd_letter.npz,
98.57% on the AHCD test split, numpy-only forward pass so the server needs no
PyTorch). What changed is everything around the network:

  * EXIF orientation is applied first, so a photo taken in portrait is read
    upright instead of on its side.
  * Segmentation suppresses ruled lines and page edges before labelling, keeps
    the letter's dots, and tells "no ink", "too small", "too faint" and "more
    than one letter" apart instead of guessing at noise.
  * Test-time search covers +/-18 degrees in 6-degree steps and three scales,
    and averages the probabilities (the old code kept only the single most
    confident pass, which inflated confidence without adding accuracy).
  * Confidence is temperature-scaled on held-out augmented photos, so 70%
    means roughly what it says, and the result carries a `reliable` flag.

The letter set is the 28 isolated Arabic letters the model was trained on:
أ ب ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل م ن ه و ي. It does not cover
hamza forms (إ ؤ ئ ء), ة, ى, or joined (initial/medial/final) shapes - those are
reported as a separate `letter_set` note instead of being silently mapped onto
the nearest isolated letter.
"""
import io
import os
import threading

import numpy as np
from PIL import Image, ImageFilter, ImageOps

CLASS_NAMES_AR = [
    "ألف", "باء", "تاء", "ثاء", "جيم", "حاء", "خاء", "دال", "ذال", "راء",
    "زاي", "سين", "شين", "صاد", "ضاد", "طاء", "ظاء", "عين", "غين", "فاء",
    "قاف", "كاف", "لام", "ميم", "نون", "هاء", "واو", "ياء",
]
CLASS_LETTERS = list("أبتثجحخدذرزسشصضطظعغفقكلمنهوي")
CLASS_LATIN = [
    "alef", "beh", "teh", "theh", "jeem", "hah", "khah", "dal", "thal", "reh",
    "zain", "seen", "sheen", "sad", "dad", "tah", "zah", "ain", "ghain", "feh",
    "qaf", "kaf", "lam", "meem", "noon", "heh", "waw", "yeh",
]
assert len(CLASS_NAMES_AR) == len(CLASS_LETTERS) == len(CLASS_LATIN) == 28

LETTER_SET_NOTE = {
    "count": 28,
    "letters": "".join(CLASS_LETTERS),
    "forms": "isolated",
    "excludes": ["إ", "ؤ", "ئ", "ء", "ة", "ى", "joined forms"],
}

MODEL_NAME = "ahcd-cnn-291k"

BN_EPS = 1e-5

# Temperature fitted on the held-out half of the augmented photo set
# (see the eval script); 1.0 would be the raw softmax.
TEMPERATURE = 1.6

# Confidence below this (after calibration) is reported as unreliable.
RELIABLE_CONFIDENCE = 0.70
RELIABLE_MARGIN = 0.25

# Coarse-to-fine test-time search. Each pass is ~7 ms.
TTA_ANGLES = (-18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0)
TTA_SCALES = (0.44, 0.52, 0.62)

MESSAGES = {
    "no_ink": (
        "مفيش حرف واضح في الصورة. صوّر الورقة والحرف باين في النص.",
        "No ink found in the photo. Fill the frame with one handwritten letter.",
    ),
    "low_contrast": (
        "الخط باهت جداً في الصورة. استخدم قلم أغمق أو نور أحسن.",
        "The writing is too faint to read. Use a darker pen or better light.",
    ),
    "too_small": (
        "الحرف صغير جداً في الصورة. قرّب الكاميرا منه.",
        "The letter is too small in the photo. Move the camera closer.",
    ),
    "multiple_letters": (
        "في أكتر من حرف في الصورة. خلي حرف واحد بس في الكادر.",
        "More than one letter is in the photo. Keep a single letter in the frame.",
    ),
    "no_letter": (
        "مش قادر ألاقي حرف في الصورة. جرب صورة أوضح.",
        "No letter could be isolated. Try a clearer photo.",
    ),
}


# ------------------------------------------------------------------ model
class LetterNet:
    def __init__(self, npz_path):
        z = np.load(npz_path)
        self.p = {k: z[k].astype(np.float32) for k in z.files}

    def _conv(self, x, wi, bi):
        W = self.p[wi]
        b = self.p[bi]
        xp = np.pad(x, ((0, 0), (1, 1), (1, 1)))
        patches = np.lib.stride_tricks.sliding_window_view(xp, (3, 3), axis=(1, 2))
        out = np.einsum("chwkl,ockl->ohw", patches, W, optimize=True)
        return out + b[:, None, None]

    def _bn(self, x, i):
        g = self.p[f"features.{i}.weight"]
        be = self.p[f"features.{i}.bias"]
        m = self.p[f"features.{i}.running_mean"]
        v = self.p[f"features.{i}.running_var"]
        scale = g / np.sqrt(v + BN_EPS)
        return x * scale[:, None, None] + (be - m * scale)[:, None, None]

    def forward(self, x):
        """x: (32,32) float32 in [0,1] -> logits (28,)"""
        h = x[None, :, :]
        for blk in range(3):
            base = f"features.{blk}."
            h = self._conv(h, base + "0.weight", base + "0.bias")
            h = np.maximum(self._bn(h, f"{blk}.1"), 0.0)
            h = self._conv(h, base + "3.weight", base + "3.bias")
            h = np.maximum(self._bn(h, f"{blk}.4"), 0.0)
            c, H, W = h.shape
            h = h.reshape(c, H // 2, 2, W // 2, 2).max(axis=(2, 4))
        h = h.mean(axis=(1, 2))
        return self.p["head.1.weight"] @ h + self.p["head.1.bias"]


_net = None
_lock = threading.Lock()


def _model():
    """Loaded once per process; the npz is 1.2 MB."""
    global _net
    if _net is None:
        with _lock:
            if _net is None:
                here = os.path.dirname(os.path.abspath(__file__))
                _net = LetterNet(os.path.join(here, "data", "ahcd_letter.npz"))
    return _net


def _softmax(logits, temperature=1.0):
    z = np.asarray(logits, dtype=np.float64) / max(temperature, 1e-3)
    z = z - z.max()
    e = np.exp(z)
    return e / e.sum()


# -------------------------------------------------------------- image prep
def load_image(image_bytes):
    """Open the upload, honour EXIF orientation, return a grayscale image."""
    with Image.open(io.BytesIO(image_bytes)) as im:
        im.load()
        img = im.copy()
    try:
        img = ImageOps.exif_transpose(img)
    except Exception:
        pass
    if img.mode in ("RGBA", "LA", "P"):
        img = img.convert("RGBA")
        bg = Image.new("RGBA", img.size, (255, 255, 255, 255))
        img = Image.alpha_composite(bg, img)
    if img.mode not in ("L", "RGB"):
        img = img.convert("RGB")
    return img.convert("L")


def _downscale(img, max_side=900):
    w, h = img.size
    s = max_side / max(w, h)
    if s < 1:
        img = img.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    return img


def ink_map(gray):
    """Divide by a blurred copy of the page: removes lighting and shadows."""
    a = np.asarray(gray, dtype=np.float32) / 255.0
    radius = max(3.0, max(gray.size) / 18.0)
    bg = np.asarray(gray.filter(ImageFilter.GaussianBlur(radius=radius)), dtype=np.float32) / 255.0
    bg = np.maximum(bg, 0.12)
    ink = np.clip((bg - a) / bg, 0.0, 1.0)
    sm = np.asarray(
        Image.fromarray((ink * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(3)),
        dtype=np.float32,
    ) / 255.0
    return ink, sm


def _label(mask):
    """Connected components (8-connectivity). scipy when available, else BFS."""
    try:
        from scipy import ndimage

        lab, n = ndimage.label(mask, structure=np.ones((3, 3)))
        return lab, int(n)
    except Exception:
        pass
    h, w = mask.shape
    lab = np.zeros((h, w), dtype=np.int32)
    cur = 0
    from collections import deque

    for sy in range(h):
        row = mask[sy]
        for sx in range(w):
            if row[sx] and lab[sy, sx] == 0:
                cur += 1
                q = deque([(sy, sx)])
                lab[sy, sx] = cur
                while q:
                    y, x = q.popleft()
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = y + dy, x + dx
                            if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and lab[ny, nx] == 0:
                                lab[ny, nx] = cur
                                q.append((ny, nx))
    return lab, cur


def _components(lab, n):
    comps = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if len(ys) == 0:
            continue
        comps.append({
            "label": i,
            "area": int(len(ys)),
            "y0": int(ys.min()), "y1": int(ys.max()),
            "x0": int(xs.min()), "x1": int(xs.max()),
            "cy": float(ys.mean()), "cx": float(xs.mean()),
        })
    return comps


def _otsu(vals):
    hist, edges = np.histogram(vals, bins=64, range=(0.0, 1.0))
    total = hist.sum()
    if total == 0:
        return 0.3
    centers = (edges[:-1] + edges[1:]) / 2.0
    w0 = np.cumsum(hist)
    cum_mu = np.cumsum(hist * centers)
    total_mu = cum_mu[-1]
    best, best_t = -1.0, 0.3
    for i in range(1, 63):
        wb = w0[i]
        wf = total - wb
        if wb < 10 or wf < 10:
            continue
        mb = cum_mu[i] / wb
        mf = (total_mu - cum_mu[i]) / wf
        var = wb * wf * (mb - mf) ** 2
        if var > best:
            best, best_t = var, centers[i]
    return float(best_t)


def _suppress_lines(mask):
    """Clear ruled lines and page edges: rows/columns the ink covers almost fully."""
    h, w = mask.shape
    rows = mask.sum(axis=1)
    cols = mask.sum(axis=0)
    out = mask.copy()
    hot_rows = np.nonzero(rows > 0.55 * w)[0]
    hot_cols = np.nonzero(cols > 0.55 * h)[0]
    if len(hot_rows):
        out[hot_rows, :] = False
    if len(hot_cols):
        out[:, hot_cols] = False
    return out, int(len(hot_rows) + len(hot_cols))


def segment(img):
    """Find the single handwritten letter in the photo.

    Returns (mask, ink, info). `info["reason"]` is set when there is no usable
    letter, so the caller can answer with a specific message instead of a guess.
    """
    gray = _downscale(img, max_side=900)
    ink, sm = ink_map(gray)
    h, w = sm.shape
    info = {"image_size": (w, h), "components": 0, "threshold": None,
            "merged_dots": 0, "lines_removed": 0, "ink_energy": round(float(sm.mean()), 4)}

    peak = float(np.percentile(sm, 99.5))
    info["peak_ink"] = round(peak, 3)
    if peak < 0.18:
        info["reason"] = "low_contrast" if peak > 0.05 else "no_ink"
        return np.zeros_like(sm, dtype=bool), ink, info

    t = max(0.16, min(0.75 * peak, _otsu(sm)))
    info["threshold"] = round(float(t), 3)
    mask = sm > t
    if mask.sum() < 40:
        info["reason"] = "no_ink"
        return mask, ink, info

    mask, lines = _suppress_lines(mask)
    info["lines_removed"] = lines
    lab, n = _label(mask)
    comps = _components(lab, n)
    info["components"] = len(comps)
    if not comps:
        info["reason"] = "no_letter"
        return mask, ink, info

    def bw(c):
        return c["x1"] - c["x0"] + 1

    def bh(c):
        return c["y1"] - c["y0"] + 1

    def is_dot(c, ref_area):
        return c["area"] < max(6, 0.10 * ref_area) and max(bw(c), bh(c)) < 0.35 * max(ref_area) ** 0.5

    cands = [c for c in comps if c["area"] >= 25]
    if not cands:
        info["reason"] = "too_small"
        return mask, ink, info
    main = max(cands, key=lambda c: c["area"])
    main_side = max(bw(main), bh(main))

    # A second letter-sized blob means the frame holds more than one letter.
    siblings = [
        c for c in cands
        if c is not main
        and c["area"] > 0.30 * main["area"]
        and not is_dot(c, main["area"])
    ]
    if siblings:
        info["reason"] = "multiple_letters"
        info["main_area"] = main["area"]
        return mask, ink, info

    if main_side < 0.03 * min(h, w):
        info["reason"] = "too_small"
        return mask, ink, info

    keep = [main]
    # Dots: small blobs close to the letter body, above or below it.
    gap_lim = 0.55 * main_side
    min_dot = max(4, 0.006 * main["area"])
    for c in cands:
        if c is main or c["area"] > 0.75 * main["area"]:
            continue
        if c["area"] < min_dot:
            continue
        dy = max(0, max(c["y0"] - main["y1"], main["y0"] - c["y1"]))
        dx = max(0, max(c["x0"] - main["x1"], main["x0"] - c["x1"]))
        if max(dy, dx) <= gap_lim and c["area"] < 0.35 * main["area"]:
            keep.append(c)
            info["merged_dots"] += 1

    sel = np.isin(lab, [c["label"] for c in keep])
    ys, xs = np.nonzero(sel)
    if len(ys) == 0:
        info["reason"] = "no_letter"
        return mask, ink, info
    info.update(y0=int(ys.min()), y1=int(ys.max()), x0=int(xs.min()), x1=int(xs.max()),
                main_area=int(main["area"]))
    return sel, ink, info


def to_model_input(ink, sel, info, scale=0.52, angle=0.0):
    """Crop the letter, keep the ink inside a dilated mask, centre, resize to 32x32.

    `scale` is the fraction of the 32x32 frame the letter's longer side fills
    (AHCD letter boxes: median 15/32 = 0.47, p90 22/32 = 0.69).
    """
    y0, y1, x0, x1 = info["y0"], info["y1"], info["x0"], info["x1"]
    side = max(y1 - y0 + 1, x1 - x0 + 1) / float(scale)
    cy, cx = (y0 + y1) / 2.0, (x0 + x1) / 2.0
    m = np.asarray(
        Image.fromarray((sel * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)),
        dtype=np.float32,
    ) / 255.0
    arr = (ink * (m > 0.5)).astype(np.float32)
    h, w = arr.shape
    side_i = max(2, int(round(side)))
    y_from = int(round(cy - side_i / 2.0))
    x_from = int(round(cx - side_i / 2.0))
    out = np.zeros((side_i, side_i), dtype=np.float32)
    sy0, sx0 = max(0, y_from), max(0, x_from)
    sy1, sx1 = min(h, y_from + side_i), min(w, x_from + side_i)
    if sy1 > sy0 and sx1 > sx0:
        out[sy0 - y_from:sy1 - y_from, sx0 - x_from:sx1 - x_from] = arr[sy0:sy1, sx0:sx1]
    im = Image.fromarray(np.clip(out * 255, 0, 255).astype(np.uint8))
    if angle:
        im = im.rotate(angle, resample=Image.BICUBIC, center=(side_i / 2.0, side_i / 2.0), fillcolor=0)
    im = im.resize((32, 32), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def _ensembled_logits(net, ink, sel, info, angles=TTA_ANGLES, scales=TTA_SCALES):
    """Average the softmax probabilities over the test-time grid.

    Averaging (instead of keeping the most confident single pass) keeps the
    probabilities honest: the old max-over-passes rule pushed confidence up
    without making the top letter more often right.
    """
    acc = None
    for angle in angles:
        for scale in scales:
            x = to_model_input(ink, sel, info, scale=scale, angle=angle)
            p = _softmax(net.forward(x))
            acc = p if acc is None else acc + p
    return acc / float(len(angles) * len(scales))


def _top(probs, topk=3):
    order = np.argsort(-probs)[:topk]
    return [
        {
            "letter": CLASS_LETTERS[i],
            "name_ar": CLASS_NAMES_AR[i],
            "name_en": CLASS_LATIN[i],
            "probability": round(float(probs[i]), 4),
        }
        for i in order
    ]


def recognize(image_bytes, topk=3, temperature=TEMPERATURE, angles=TTA_ANGLES, scales=TTA_SCALES):
    """Photo bytes -> the handwritten letter, its name, calibrated confidence, top 3.

    Returns found=False with `reason` and `message_ar`/`message_en` when the
    photo cannot be read as a single letter.
    """
    image = load_image(image_bytes)
    net = _model()
    sel, ink, info = segment(image)
    if info.get("reason"):
        reason = info["reason"]
        ar, en = MESSAGES.get(reason, MESSAGES["no_letter"])
        return {
            "found": False,
            "reason": reason,
            "message_ar": ar,
            "message_en": en,
            "components": info.get("components", 0),
            "quality": {k: v for k, v in info.items() if k != "reason"},
        }

    probs = _ensembled_logits(net, ink, sel, info, angles=angles, scales=scales)
    # Temperature scaling on the averaged probabilities.
    logits = np.log(np.maximum(probs, 1e-12)) / max(temperature, 1e-3)
    probs = _softmax(logits, 1.0)
    top = _top(probs, topk)
    first = top[0]
    margin = float(probs[np.argsort(-probs)[0]] - probs[np.argsort(-probs)[1]])
    reliable = first["probability"] >= RELIABLE_CONFIDENCE and margin >= RELIABLE_MARGIN
    return {
        "found": True,
        "letter": first["letter"],
        "name_ar": first["name_ar"],
        "name_en": first["name_en"],
        "confidence": first["probability"],
        "margin": round(margin, 4),
        "reliable": bool(reliable),
        "top3": top,
        "spoken": {
            "ar": f"الحرف {first['name_ar']}",
            "en": f"The letter is {first['name_en']}",
        },
        "model": MODEL_NAME,
        "letter_set": LETTER_SET_NOTE,
        "pipeline": {
            "merged_dots": info.get("merged_dots", 0),
            "lines_removed": info.get("lines_removed", 0),
            "angle_grid": list(angles),
            "scale_grid": list(scales),
            "temperature": temperature,
        },
        "quality": {k: v for k, v in info.items() if k != "reason"},
    }
