# Matcha-TTS Asante Twi — sherpa-onnx bundle

Acoustic models (epoch 45, pick one):
- **`twi_ep045_steps4.onnx`** — **default**, 4 ODE steps, ~4× realtime on CPU. Best quality.
- `twi_ep045_steps2.onnx` — **fast** option, 2 ODE steps, ~11× realtime. Noticeably faster but with some quality loss; use when speed matters more than fidelity.

Shared components:
- **Vocoder:** `vocos-22khz-univ.onnx` (Vocos, universal)
- **Phonemizer:** espeak-ng `lfn` voice (`espeak-ng-data/`), tokens in `tokens.txt`

## Run (Python, only needs `sherpa-onnx`)
```bash
pip install -U sherpa-onnx
# one zip with everything (or grab files individually from this repo):
curl -L -o nano-twi.zip https://github.com/michsethowusu/nano-twi/releases/download/v1.0/nano-twi-sherpa-onnx.zip
unzip nano-twi.zip
curl -O https://raw.githubusercontent.com/michsethowusu/nano-twi/main/examples/python/synthesize.py
python3 synthesize.py --model-dir ./nano-twi --text "Awurade ne me hwɛfoɔ." --out twi.wav
```
Add `--acoustic twi_ep045_steps2.onnx` for the faster, lower-quality model.

`sample.wav` is a reference rendering. See https://github.com/michsethowusu/nano-twi for Python/web/mobile examples.

## Compatibility
espeak-ng is embedded in sherpa-onnx (desktop/Android/iOS/WASM) — you never install it; you only
ship the `espeak-ng-data/` folder from this bundle. **Use this bundle's `espeak-ng-data/` as-is**
(built with eSpeak NG 1.52.0; the model was trained on those phonemes — don't substitute another).
Verified with **sherpa-onnx ≥ 1.12** (1.12.x and 1.13.x); use a ≥1.12 build on any platform.
