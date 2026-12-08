# Single-letter recognition: backup of the removed code (8 Dec 2026)

The single-letter deep-learning feature was removed from VisionMate on 8 December 2026:
the Django endpoints, the public test page, and the single-letter mode in the app.
This folder keeps the backend code exactly as it was running, so it can be restored.

These are the live copies from `/home/visionmate33313/app` on PythonAnywhere, taken
just before deletion:

- `config_urls.py`: the project urlconf as it was, with the import on line 6 and the
  three letter routes on lines 14-16.
- `letter_api.py`: the letter views and the `/letter-test/` page. Imports `vision.letters`.
- `letters.py`: the first pipeline, numpy-only inference on `vision/data/ahcd_letter.npz`.
- `letters2.py`: the improved pipeline (dot filtering, photo-quality checks), deployed 7 Dec.

## Not in this folder

The model weights: `vision/data/ahcd_letter.npz`, `ahcd_letter_v1.npz`, `ahcd_letter_v2.npz`
(about 1.2 MB each). The complete archive, weights included, is on the PythonAnywhere
account at `/home/visionmate33313/backups/visionmate-letter-feature-2026-12-08.tar.gz`,
also unpacked in `/home/visionmate33313/backups/letter-feature/`.
The weights can be regenerated from https://github.com/ahmedmohamed33313/arabic-chars-cnn
(`train_ahcd.py`, AHCD dataset).

## To restore

1. Copy the three `.py` files back into `vision/`, and the `.npz` weights into `vision/data/`.
2. Re-add the import and the three routes to `config/urls.py` (compare with `config_urls.py`).
3. Reload the web app.

## App side

The Flutter letter screen, the two-mode hub, the `recognizeLetter` API call, the models
and the tests are in git history at commit `44dcb8b`; they were removed in `55ddc72`.
