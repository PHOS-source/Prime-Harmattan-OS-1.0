# Download the AI Models and the English (Male) Voice

GitHub does not accept files that are larger than 100 MB. The repository does not include the two AI models and the English (Male) voice file. The Android image build uses these files. Download them and put them in the `Prime Harmattan OS 1.0` folder before you make the Android image.

## 1. Files to download

| File | Put it in this folder | Size (bytes) | SHA-256 |
| --- | --- | ---: | --- |
| `microsoft_Phi-4-mini-instruct-Q4_K_M.gguf` | `Phi-4-mini-instruct/` | 2491874688 | `01999f17c39cc3074afae5e9c539bc82d45f2dd7faa3917c66cbef76fce8c0c2` |
| `Ministral-3-3B-Instruct-2512-Q4_K_M.gguf` | `Ministral 3 3b instruct/` | 2147023008 | `9ed150d4367e68df0ac8e1540f6ddc65b42d0ee26378329d1ecbca60f93fc5f8` |
| `en_US-ryan-high.onnx` | `system/share/prime/voices/en-male/` | 120786792 | `b3990d7606e183ec8dbfba70a4607074f162de1a0c412e0180d1ff60bb154eca` |

These sizes and hashes match the files used to make Prime Harmattan OS 1.0.

You need `curl` and about 5 GB of free disk space.

## 2. Download the English (Male) voice

The voice uses the Piper model `en_US-ryan-high`.

### Option A: Use the download script (recommended)

```bash
bash scripts/fetch-voices.sh
```

The script downloads the English (Male) voice and the Asante Twi voice. Then it checks the SHA-256 hash of the files.

### Option B: Download the file by hand

```bash
curl -L --fail -C - \
  -o "system/share/prime/voices/en-male/en_US-ryan-high.onnx" \
  "https://huggingface.co/rhasspy/piper-voices/resolve/main/en/en_US/ryan/high/en_US-ryan-high.onnx"
```

The files `en_US-ryan-high.onnx.json` and `voice.conf` are already in the repository. Keep their names the same. The file `en_US-ryan-high.onnx` must be in the same folder.

Check the file:

```bash
ls -l "system/share/prime/voices/en-male/en_US-ryan-high.onnx"
sha256sum "system/share/prime/voices/en-male/en_US-ryan-high.onnx"
```

The size must be `120786792` bytes. The SHA-256 must be `b3990d7606e183ec8dbfba70a4607074f162de1a0c412e0180d1ff60bb154eca`.

## 3. Download Phi-4-mini-instruct (Q4_K_M)

Source: `bartowski/microsoft_Phi-4-mini-instruct-GGUF` on Hugging Face.

```bash
mkdir -p "Phi-4-mini-instruct"
curl -L --fail -C - \
  -o "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf" \
  "https://huggingface.co/bartowski/microsoft_Phi-4-mini-instruct-GGUF/resolve/main/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
```

Check the file:

```bash
ls -l "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
sha256sum "Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf"
```

The size must be `2491874688` bytes. The SHA-256 must be `01999f17c39cc3074afae5e9c539bc82d45f2dd7faa3917c66cbef76fce8c0c2`.

## 4. Download Ministral-3-3B-Instruct (Q4_K_M)

Source: `mistralai/Ministral-3-3B-Instruct-2512-GGUF` on Hugging Face.

```bash
mkdir -p "Ministral 3 3b instruct"
curl -L --fail -C - \
  -o "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf" \
  "https://huggingface.co/mistralai/Ministral-3-3B-Instruct-2512-GGUF/resolve/main/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
```

Check the file:

```bash
ls -l "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
sha256sum "Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf"
```

The size must be `2147023008` bytes. The SHA-256 must be `9ed150d4367e68df0ac8e1540f6ddc65b42d0ee26378329d1ecbca60f93fc5f8`.

## 5. Check the folder layout

Use this layout in the `Prime Harmattan OS 1.0` folder:

```
Prime Harmattan OS 1.0/
├── APKs/
│   ├── Eliminate_Slime_027fc868.apk
│   ├── Minecraft - Pocket Edition 1.1.5.0 (872010500) aka_ 1.1.5 (x86-jb).apk
│   └── ...
├── Ministral 3 3b instruct/
│   └── Ministral-3-3B-Instruct-2512-Q4_K_M.gguf
├── Phi-4-mini-instruct/
│   └── microsoft_Phi-4-mini-instruct-Q4_K_M.gguf
└── system/share/prime/voices/en-male/
    ├── en_US-ryan-high.onnx
    ├── en_US-ryan-high.onnx.json
    └── voice.conf
```

Linux is case sensitive. Keep the folder names and file names exactly as shown. The folder `Ministral 3 3b instruct` has spaces in its name.

## 6. Make the Android image

Run the Android build in Linux or WSL2:

```bash
make build-android
```

The build does these steps:

| File in the project folder | Where it goes in the image |
| --- | --- |
| `Phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf` | `/sdcard/PrimeOS/models/phi-4-mini-instruct/` |
| `Ministral 3 3b instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf` | `/sdcard/PrimeOS/models/ministral-3-3b-instruct/` |
| `system/share/prime/voices/en-male/` | `/usr/share/prime/voices/en-male/` |
| Every `.apk` and `.xapk` file in `APKs/` | `/sdcard/PrimeOS/APKs/` |

The script `scripts/build-android.sh` makes the ext4 rootfs larger when the models are present. The two models add about 4.6 GB to `prime-os-rootfs.img`. You need about 8 GB of free space on the phone for this image.

The models and APKs go into `out/android/prime-os-rootfs.img` only. The build packs `initramfs.cpio.gz` and `boot-prime-os.img` without the `/sdcard/PrimeOS/models` and `/sdcard/PrimeOS/APKs` folders. This keeps the initramfs small. The log shows:

```
[prime-os] Packing initramfs without /sdcard/PrimeOS/models and /sdcard/PrimeOS/APKs...
```

Do not flash `boot-prime-os.img` to a phone. It holds the whole OS in the RAM disk and does not fit a phone boot partition. To use the models on a phone, copy `prime-os-rootfs.img` to `/sdcard/PrimeOS/prime-os-rootfs.img` and use the dual-boot image (see `docs/SETUP_AND_RUN_PRIME_HARMATTAN_OS.md`).

The build runs `scripts/check-initramfs.sh` on `initramfs.cpio.gz`. The build stops if `/init` is missing or if a model or APK file is in the initramfs.

Look for these lines in the build log:

```
[prime-os] Installed Phi-4-mini-instruct model for Prime AOS
[prime-os] Installed Ministral-3-3B-Instruct model for .gguf ai model runner
INSTALL offline voices
```

If a model is missing, the build prints a warning and the image starts without that model. The OS still boots, but the AI model and the voice do not work.

## 7. Check the files in the image

The ARM64 Buildroot output folder is `out/build-arm64-android/target/`. Run:

```bash
ls -l "out/build-arm64-android/target/sdcard/PrimeOS/models/phi-4-mini-instruct/"
ls -l "out/build-arm64-android/target/sdcard/PrimeOS/models/ministral-3-3b-instruct/"
ls -l "out/build-arm64-android/target/usr/share/prime/voices/en-male/"
ls -l "out/build-arm64-android/target/sdcard/PrimeOS/APKs/"
```

After you boot the OS on the phone, the same files are at these paths:

- `/sdcard/PrimeOS/models/phi-4-mini-instruct/microsoft_Phi-4-mini-instruct-Q4_K_M.gguf`
- `/sdcard/PrimeOS/models/ministral-3-3b-instruct/Ministral-3-3B-Instruct-2512-Q4_K_M.gguf`
- `/usr/share/prime/voices/en-male/en_US-ryan-high.onnx`

## 8. APKs that are also not in the repository

GitHub also rejects these three APKs because each one is larger than 100 MB:

| File | Size (bytes) | Note |
| --- | ---: | --- |
| `APKs/Subway_Surfers_City_2.8.1.xapk` | 251600336 | XAPK with the base APK and `config.arm64_v8a.apk`. |
| `APKs/base.apk` | 141664385 | WhatsApp split base APK. It needs the matching `split_config.*.apk` files. |
| `APKs/Rednote/base.apk` | 152281667 | RedNote split base APK. It needs the matching `split_config.*.apk` files. |

The build works without these files. The APKs that are in `APKs/` (`Minecraft` and `Eliminate_Slime_027fc868.apk`) are copied into the image at `/sdcard/PrimeOS/APKs/`.

To add one of the three large APKs, put it at the path shown in the table, then make the image again. The build copies every APK file it finds in `APKs/`. If a file is missing, the build prints a warning and continues.

For the files above, use the exact version that goes with the OS. The WhatsApp and RedNote files are split APKs. Use `adb install-multiple` with their `split_config` files, or use a full (non-split) APK.
