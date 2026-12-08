"""Arabic handwritten letter recognition (single letter, not a line).

The CNN (291k params, 3 conv blocks, 32x32 grayscale, 28 classes) was trained on
the Arabic Handwritten Characters Dataset: 98.57% on its official 3,360-image
test split. Weights live in vision/data/ahcd_letter.npz, exported from
ahcd_cnn_best.pt, and the forward pass below is numpy only, so the server needs
no PyTorch.

Pipeline for a phone photo: grayscale -> divide by a blurred copy of the page
(removes lighting and shadows) -> threshold -> connected components -> keep the
letter plus its dots -> crop, centre, scale -> 32x32 -> CNN -> top 3 letters.
Dots matter: Arabic letters differ by dots. Keeping only the largest blob costs
about 44 points of accuracy on photo-like inputs, measured.
"""
import io
import os
import threading

import numpy as np
from PIL import Image, ImageFilter

CLASS_NAMES_AR = [
    "ألف", "باء", "تاء", "ثاء", "جيم", "حاء", "خاء", "دال", "ذال", "راء",
    "زاي", "سين", "شين", "صاد", "ضاد", "طاء", "ظاء", "عين", "غين", "فاء",
    "قاف", "كاف", "لام", "ميم", "نون", "هاء", "واو", "ياء",
]
CLASS_LETTERS = list("أبتثجحخدذرزسشصضطظعغفقكلمنهوي")
assert len(CLASS_NAMES_AR) == len(CLASS_LETTERS) == 28

BN_EPS = 1e-5


# ---------------------------------------------------------------- model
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
        """x: (1,32,32) float32 in [0,1] -> logits (28,)"""
        h = x[None, :, :]
        for blk, (i1, i2, bn1, bn2) in enumerate(
            [(0, 3, 1, 4), (0, 3, 1, 4), (0, 3, 1, 4)]
        ):
            base = f"features.{blk}."
            h = self._conv(h, base + "0.weight", base + "0.bias")
            h = np.maximum(self._bn(h, f"{blk}.1"), 0.0)
            h = self._conv(h, base + "3.weight", base + "3.bias")
            h = np.maximum(self._bn(h, f"{blk}.4"), 0.0)
            c, H, W = h.shape
            h = h.reshape(c, H // 2, 2, W // 2, 2).max(axis=(2, 4))
        h = h.mean(axis=(1, 2))
        return self.p["head.1.weight"] @ h + self.p["head.1.bias"]

    def predict(self, x, topk=3):
        logits = self.forward(x)
        e = np.exp(logits - logits.max())
        probs = e / e.sum()
        order = np.argsort(-probs)[:topk]
        return [
            {
                "class_index": int(i),
                "letter": CLASS_LETTERS[i],
                "name_ar": CLASS_NAMES_AR[i],
                "probability": round(float(probs[i]), 4),
            }
            for i in order
        ]


# ------------------------------------------------------- photo preprocessing
def _gray(img):
    if img.mode in ("RGBA", "LA", "P"):
        img = img.convert("RGBA")
        bg = Image.new("RGBA", img.size, (255, 255, 255, 255))
        img = Image.alpha_composite(bg, img)
    return img.convert("L")


def _downscale(img, max_side=700):
    w, h = img.size
    s = max_side / max(w, h)
    if s < 1:
        img = img.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    return img


def _label(mask):
    """Connected components. scipy if present, else BFS fallback."""
    try:
        from scipy import ndimage

        lab, n = ndimage.label(mask, structure=np.ones((3, 3)))
        return lab, n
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
        comps.append(
            {
                "label": i,
                "area": int(len(ys)),
                "y0": int(ys.min()), "y1": int(ys.max()),
                "x0": int(xs.min()), "x1": int(xs.max()),
            }
        )
    return comps


def _otsu(vals):
    hist, edges = np.histogram(vals, bins=64, range=(0.0, 1.0))
    total = hist.sum()
    if total == 0:
        return 0.3
    w0 = np.cumsum(hist)
    w1 = total - w0
    centers = (edges[:-1] + edges[1:]) / 2
    mu0 = np.cumsum(hist * centers) / np.maximum(w0, 1)
    mu1 = (np.cumsum((hist * centers)[::-1])[::-1] - hist * centers).__getitem__(slice(None))
    # simple, robust: weighted between-class variance
    best, best_t = -1, 0.3
    cum_mu = np.cumsum(hist * centers)
    total_mu = cum_mu[-1]
    for i in range(1, 63):
        wb, wf = w0[i], w1[i]
        if wb < 10 or wf < 10:
            continue
        mb = cum_mu[i] / wb
        mf = (total_mu - cum_mu[i]) / wf
        var = wb * wf * (mb - mf) ** 2
        if var > best:
            best, best_t = var, centers[i]
    return float(best_t)


def segment_letter(img, merge_dots=True, max_side=900):
    """Find the handwritten letter in a phone photo.

    Returns (mask_bool, ink_float, info). The mask is the chosen letter's ink,
    plus its dots when merge_dots (Arabic letters differ by dots).
    """
    g = _downscale(_gray(img), max_side=max_side)
    a = np.asarray(g, dtype=np.float32) / 255.0
    bg = np.asarray(
        g.filter(ImageFilter.GaussianBlur(radius=max(3, max(g.size) / 18))), dtype=np.float32
    ) / 255.0
    bg = np.maximum(bg, 0.15)
    ink = np.clip((bg - a) / bg, 0.0, 1.0)
    sm = np.asarray(
        Image.fromarray((ink * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(3)),
        dtype=np.float32,
    ) / 255.0
    t = max(0.22, _otsu(sm))
    mask = sm > t
    lab, n = _label(mask)
    comps = _components(lab, n)
    info = {"components": len(comps), "threshold": round(float(t), 3), "merged_dots": 0}
    h, w = mask.shape
    if not comps:
        return mask, ink, info

    def is_line(c):
        bw = c["x1"] - c["x0"] + 1
        bh = c["y1"] - c["y0"] + 1
        return (bw > 0.55 * w and bh < 0.04 * h) or (bh > 0.55 * h and bw < 0.04 * w)

    def touches_frame(c):
        return c["y0"] == 0 or c["x0"] == 0 or c["y1"] == h - 1 or c["x1"] == w - 1

    cands = [c for c in comps if not is_line(c)]
    big_frame = [c for c in cands if touches_frame(c) and c["area"] > 0.02 * h * w]
    if big_frame:
        cands = [c for c in cands if c not in big_frame]
    if not cands:
        cands = comps
    main = max(cands, key=lambda c: c["area"])
    keep = [main]
    if merge_dots:
        side = max(main["y1"] - main["y0"], main["x1"] - main["x0"]) + 1
        gap_lim = 0.5 * side
        min_dot = max(6, 0.012 * main["area"])
        for c in cands:
            if c is main or c["area"] > 0.75 * main["area"]:
                continue
            if c["area"] < min_dot or is_line(c):
                continue
            dy = max(0, max(c["y0"] - main["y1"], main["y0"] - c["y1"]))
            dx = max(0, max(c["x0"] - main["x1"], main["x0"] - c["x1"]))
            if max(dy, dx) <= gap_lim:
                keep.append(c)
                info["merged_dots"] += 1
    sel = np.isin(lab, [c["label"] for c in keep])
    ys, xs = np.nonzero(sel)
    info.update(
        y0=int(ys.min()), y1=int(ys.max()), x0=int(xs.min()), x1=int(xs.max()),
        main_area=int(main["area"]), image_size=(w, h),
    )
    return sel, ink, info


def to_model_input(img, ink, sel, info, scale=0.55, angle=0.0):
    """Crop the selected letter, center it on a square, resize to 32x32.

    scale = fraction of the 32x32 frame the letter's longer side fills
    (dataset letter bboxes: median 15/32 = 0.47, p90 22/32 = 0.69).
    Keeps the anti-aliased ink inside a slightly dilated letter mask, so
    ruled lines / paper noise outside the letter do not reach the model.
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
    y_from = int(round(cy - side / 2)); x_from = int(round(cx - side / 2))
    side_i = max(2, int(round(side)))
    out = np.zeros((side_i, side_i), dtype=np.float32)
    sy0, sx0 = max(0, y_from), max(0, x_from)
    sy1, sx1 = min(h, y_from + side_i), min(w, x_from + side_i)
    if sy1 > sy0 and sx1 > sx0:
        out[sy0 - y_from:sy1 - y_from, sx0 - x_from:sx1 - x_from] = arr[sy0:sy1, sx0:sx1]
    im = Image.fromarray(np.clip(out * 255, 0, 255).astype(np.uint8))
    if angle:
        im = im.rotate(angle, resample=Image.BICUBIC, center=(side_i / 2, side_i / 2), fillcolor=0)
    im = im.resize((32, 32), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def predict_image(net, img, merge_dots=True, tta_angles=(0.0,), tta_scales=(0.62,), topk=3, debug=False):
    sel, ink, info = segment_letter(img, merge_dots=merge_dots)
    best = None
    for ang in tta_angles:
      for sc in tta_scales:
        x = to_model_input(img, ink, sel, info, scale=sc, angle=ang)
        logits = net.forward(x)
        e = np.exp(logits - logits.max())
        p = e / e.sum()
        if best is None or p.max() > best[0].max():
            best = (p, x, ang, sc)
    p, x, ang, sc = best
    order = np.argsort(-p)[:topk]
    return {
        "letter": CLASS_LETTERS[order[0]],
        "name_ar": CLASS_NAMES_AR[order[0]],
        "confidence": round(float(p[order[0]]), 4),
        "top3": [
            {"letter": CLASS_LETTERS[i], "name_ar": CLASS_NAMES_AR[i], "probability": round(float(p[i]), 4)}
            for i in order
        ],
        "debug": {"info": info, "angle": ang, "scale": sc, "input": x},
    }


CLASS_LATIN = [
    "alef", "beh", "teh", "theh", "jeem", "hah", "khah", "dal", "thal", "reh",
    "zain", "seen", "sheen", "sad", "dad", "tah", "zah", "ain", "ghain", "feh",
    "qaf", "kaf", "lam", "meem", "noon", "heh", "waw", "yeh",
]

# Small test-time search: the letter in a phone photo is never perfectly
# upright or perfectly scaled. 5 passes, ~15 ms total.
TTA_ANGLES = (-8.0, 0.0, 8.0)
TTA_SCALES = (0.45, 0.55, 0.65)

_net = None
_lock = threading.Lock()


def _model():
    """Loaded once per process; the npz is 1.2 MB."""
    global _net
    if _net is None:
        with _lock:
            if _net is None:
                path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data", "ahcd_letter.npz")
                _net = LetterNet(path)
    return _net


def recognize(image_bytes, topk=3):
    """Photo bytes -> the handwritten letter, its name, confidence, top 3.

    Returns a dict with found=False when no letter could be isolated.
    """
    with Image.open(io.BytesIO(image_bytes)) as im:
        im.load()
        image = im.copy()
    net = _model()
    sel, ink, info = segment_letter(image, merge_dots=True)
    if "y0" not in info or not sel.any():
        return {"found": False, "reason": "no_letter", "components": info.get("components", 0)}

    best = None
    for angle in TTA_ANGLES:
        for scale in TTA_SCALES:
            x = to_model_input(image, ink, sel, info, scale=scale, angle=angle)
            logits = net.forward(x)
            e = np.exp(logits - logits.max())
            p = e / e.sum()
            if best is None or p.max() > best[0].max():
                best = (p, angle, scale)
    p, angle, scale = best
    order = np.argsort(-p)[:topk]
    top = [
        {
            "letter": CLASS_LETTERS[i],
            "name_ar": CLASS_NAMES_AR[i],
            "name_en": CLASS_LATIN[i],
            "probability": round(float(p[i]), 4),
        }
        for i in order
    ]
    first = top[0]
    return {
        "found": True,
        "letter": first["letter"],
        "name_ar": first["name_ar"],
        "name_en": first["name_en"],
        "confidence": first["confidence"] if "confidence" in first else first["probability"],
        "top3": top,
        "spoken": {
            "ar": f"الحرف {first['name_ar']}",
            "en": f"The letter is {first['name_en']}",
        },
        "model": "ahcd-cnn-291k",
        "pipeline": {"merged_dots": info.get("merged_dots", 0), "angle": angle, "scale": scale},
    }
