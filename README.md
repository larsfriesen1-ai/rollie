# Rollie

**QR & barcode scanning built into the stock iOS 7 Camera — drawn to match the stock camera chrome.**

Rollie is a Theos/MobileSubstrate tweak for the **iPhone 4S on iOS 7.1.2** (armv7).
It adds a small QR pill to the Camera app's top bar. Tap it (or two-finger
double-tap anywhere in the camera) and a full-screen scanner opens that is
laid out like the stock camera: the same translucent pills, the same yellow
mode dial, the same ring shutter, the same corner thumbnail.

It decodes QR codes and the usual 1D/2D barcodes, then acts on them: open
websites, download files, read Wi-Fi passwords, call, text, mail, open Maps,
copy contact cards, open Cydia packages and App Store links.

![Rollie layout reference](docs/ui-layout.png)

*Layout reference rendered from the tweak's own metrics (320 × 480 pt @2×) —
not a device screenshot. Left: the stock camera with the Rollie pill injected.
Right: the Rollie scanner in QR mode.*

A ready-to-install package is committed at
[`dist/com.rollie.camqr_1.0.0_iphoneos-arm.deb`](dist/com.rollie.camqr_1.0.0_iphoneos-arm.deb)
and rebuilt by CI on every push.

---

## Compatibility

| | |
|---|---|
| Device | iPhone 4S (armv7). Also runs on other armv7 iOS 7 devices |
| Firmware | iOS 7.0 – 7.1.2 (built with deployment target 7.0) |
| Depends | `mobilesubstrate`, `firmware (>= 7.0)` |
| Package | `com.rollie.camqr` 1.0.0, `iphoneos-arm` |
| Not supported | arm64 devices, rootless jailbreaks (this is a rootful `/Library` tweak) |

The `.deb` is verified by CI to contain an **armv7 Mach-O** dylib with
`LC_VERSION_MIN_IPHONEOS 7.0`, install into
`/Library/MobileSubstrate/DynamicLibraries/`, and target the
`com.apple.camera` bundle only.

Every symbol the dylib imports is available on iOS 7.0 — CI builds with
warnings-as-errors and the binary has **no weak imports left**. Two Core Image
QR symbols (`CIDetectorTypeQRCode`, `CIQRCodeFeature`) only exist from iOS 8,
so Rollie resolves them with `dlsym`/`NSClassFromString` at runtime instead of
linking them. On iOS 7.1.2 live scanning therefore runs entirely on
`AVCaptureMetadataOutput` (which is iOS 7 native); the freeze-frame decoder and
the video-frame fallback switch themselves on automatically on iOS 8+.

---

## Install

### 1. As a Cydia source (nicest)

The `docs/` folder in this repo *is* a Cydia repository (Packages, Packages.gz,
Release, `debs/`). Publish it with GitHub Pages once:

> Repository **Settings → Pages → Source: Deploy from a branch → Branch: `main`, folder: `/docs`**

Then in Cydia: **Sources → Edit → Add** and enter
`https://<your-user>.github.io/rollie/`. Install **Rollie** and respring.

### 2. Directly over SSH

```sh
scp dist/com.rollie.camqr_1.0.0_iphoneos-arm.deb root@iphone:/var/root/
ssh root@iphone 'dpkg -i /var/root/com.rollie.camqr_1.0.0_iphoneos-arm.deb; killall -9 Camera'
```

(Default root password on iOS 7 is `alpine` — change it before doing this.)

### 3. From the phone

Copy the `.deb` to the phone, open it in Filza/iFile and tap **Installer**, or
`dpkg -i` it from MobileTerminal. No respring is needed for the Camera app:
it loads the tweak the next time it launches.

---

## Using it

1. Open the stock **Camera** app.
2. Tap the small **QR pill** sitting just right of the flash button —
   or **two-finger double-tap** anywhere on the camera screen.
   (Long-press the pill to open Rollie straight into Photo mode.)
3. Rollie opens in **QR** mode and starts scanning immediately.

Inside Rollie:

| Control | What it does |
|---|---|
| Mode dial (bottom) | `VIDEO · PHOTO · SQUARE · PANO · QR` — selected mode goes yellow, exactly like stock |
| Chevron at the top | Pulls down the options panel (grid, timer, HDR, sound, auto-open, **Close Rollie**) |
| Flash pill | Cycles Off → Auto → On; in QR/Video mode it toggles the torch |
| `HDR` pill | Software HDR tone mapping for stills |
| Filters pill (◎) | Mono / Noir / Fade / Chrome / Instant, applied to stills |
| `1x 2x 3x` capsule | Digital zoom presets (the 4S has a single lens) |
| Ring shutter | Photo: capture · Video: start/stop recording · QR: freeze the frame and decode it |
| Thumbnail | Opens Photos |
| Flip button | Front/back camera |
| Swipe down | Close Rollie and return to the stock camera |

Scanning is live: the first code Rollie sees is boxed in yellow and its payload
is shown in a chip; a result sheet opens with the actions for that payload.

---

## What it can scan, and what it does with it

| Payload | Actions |
|---|---|
| `http` / `https` / `ftp` | Open in Safari, download the file, copy, share, search |
| Any URL that points at a file (`.zip .deb .ipa .dmg .pdf .mp3 .mp4 …`) | Download to `/var/mobile/Media/Rollie/Downloads`, then share (iFile/Filza/Mail) |
| `cydia://`, `sileo://`, `zbra://`, `.deb` links | Open the package manager, or download the .deb |
| `itms-apps://`, App Store web links | Open the App Store |
| `WIFI:T:WPA;S:…;P:…;;` | Shows SSID / security / password, one tap copies the password |
| `mailto:`, `MATMSG:` | Compose e-mail |
| `tel:`, `sms:` / `SMSTO:` | Call or message |
| `geo:`, map links | Open Maps |
| `BEGIN:VCARD`, `MECARD:` | Contact card, one tap copies the vCard |
| `otpauth://` | Copy the one-time code |
| `magnet:?` | Copy / open the magnet link |
| Any other `scheme://` | Try to open it, or say which app is missing |
| EAN-8/13, UPC-E, Code 39/93/128, PDF417 | Show the code, search it, copy it |
| Plain text | Copy, share, search the web |

Every scan can also be copied, shared through the iOS 7 share sheet, and is
kept in a history list (History button in the result sheet, 200 entries).

### Where things live

| Path | Contents |
|---|---|
| `/var/mobile/Library/Preferences/com.rollie.camqr.plist` | Rollie settings |
| `/var/mobile/Library/Rollie/history.plist` | Scan history |
| `/var/mobile/Media/Rollie/Downloads/` | Files downloaded from QR codes |

---

## Building from source

The source is a normal Theos project:

```
Makefile                 # TARGET = iphone:clang:10.3:7.0, ARCHS = armv7
control                  # dpkg control (com.rollie.camqr)
rollie/                  # the tweak: sources + Rollie.plist filter
  Tweak.xm               # Logos hooks (UIWindow / UIViewController)
  RLPresenter.m          # injects the QR pill into Camera's window
  RLScannerViewController.m  # the camera UI + QR engine
  RLChrome.m             # stock-look pills, shutter, mode dial, zoom pill
  RLTheme.m              # colours, fonts and vector glyphs (no image assets)
  RLLinkParser.m         # payload classification + actions
  RLDownloadManager.m    # NSURLSession downloads + progress HUD
  RLResultViewController.m, RLHistoryStore.m, RLSettings.m
scripts/                 # make-repo.sh, verify-deb.py, ci-digest.py
dist/                    # the built .deb
docs/                    # generated Cydia repo (GitHub Pages root)
```

Local build (Theos on Linux/macOS):

```sh
export THEOS=~/theos
# iPhoneOS 10.3 is the newest SDK that still ships armv7 slices
$THEOS/bin/install-sdk iPhoneOS10.3
make package FINALPACKAGE=1        # -> packages/com.rollie.camqr_1.0.0_iphoneos-arm.deb
```

CI does exactly this in [`.github/workflows/build.yml`](.github/workflows/build.yml):
it installs Theos + the Linux iOS toolchain, builds, runs
`scripts/verify-deb.py` against the package, regenerates `docs/`, and commits
the new `.deb` back to the branch.

---

## How it works

* **Injection.** The tweak is filtered to `com.apple.camera`. It hooks only
  `UIWindow` and `UIViewController` — classes that are guaranteed to exist — and
  installs a 30 pt QR pill into the camera's window, styled like the stock
  chrome (dark translucent circle, 1 pt white hairline). No camera internals
  (`CAMCameraViewController`, `CAMModeDial`, …) are touched, so the stock
  camera keeps working exactly as before.
* **The scanner is its own camera.** Rollie runs its own `AVCaptureSession`
  instead of borrowing the stock camera's, so it can't corrupt the stock
  preview. It uses `AVCaptureSessionPreset640x480` in QR mode (cheap on the A5)
  and `AVCaptureSessionPresetPhoto` elsewhere.
* **Detection.** Live decoding uses `AVCaptureMetadataOutput` with every
  metadata type the device reports (`availableMetadataObjectTypes`). If a device
  or firmware can't report machine-readable objects, Rollie falls back to
  throttled `AVCaptureVideoDataOutput` frames decoded with
  `CIDetectorTypeQRCode`. The shutter in QR mode captures a still and runs the
  same `CIDetector` over it, so you can scan codes that are too far away or
  printed small.
* **No image assets.** Every glyph — bolt, chevron, camera flip, QR, filters,
  grid, timer — is drawn as a `UIBezierPath` at the exact size needed, so the
  deb is ~65 KB and the chrome stays crisp at the 4S's 2× scale.

---

## Known limitations (iPhone 4S hardware, on purpose)

* **Mode dial says `VIDEO PHOTO SQUARE PANO QR`.** The reference screenshot
  shows `SLO-MO … PORTRAIT`, which the 4S can't shoot (no 120 fps, no depth
  camera). The *style* of the dial — uppercase, letter-spaced, yellow selected
  label — is identical to stock.
* **PANO** shows a notice; use the stock camera for panoramas. Everything else
  in the dial is real.
* **HDR** is single-shot software tone mapping (highlight/shadow recovery), not
  a multi-exposure merge.
* **Filters** apply to captured photos, not the live preview (the A5 can't
  afford a live Core Image chain next to a 8 MP still pipeline).
* **QR mode's shutter** is a "confirm scan" button on iOS 7: it takes the still
  and immediately opens the code that was framed a moment ago. Decoding a
  *frozen* frame needs Core Image's QR detector, which Apple only shipped in
  iOS 8 — on newer firmware the same button decodes the still itself.
* **Video** records without audio, to avoid the iOS 7 microphone prompt.
* **Wi-Fi codes** can't be joined programmatically on iOS 7 — Rollie shows the
  credentials and copies the password.
* **Contact cards** are copied to the clipboard rather than imported into
  Contacts (avoids an AddressBook permission prompt inside the Camera process).
* **Zoom** is digital (1×/2×/3×); the 4S has one rear lens.
* The QR pill sits at the top-left of the camera, right of the flash button. If
  a future tweak also puts a button there, they can overlap.

---

## Troubleshooting

**The QR pill doesn't appear.** Make sure the tweak is loaded:
`ls /Library/MobileSubstrate/DynamicLibraries/Rollie.*` should show both files,
and `grep Rollie /var/log/syslog` (or `tail -f /var/log/syslog | grep -i substrate`)
should show it being injected into `Camera`. Kill the Camera app
(`killall -9 Camera`) and reopen it. The two-finger double-tap works even if
the pill is hidden behind another tweak's UI.

**"Camera is busy".** Another camera session is already running (usually the
stock camera's). Rollie retries automatically; closing other camera apps fixes
it.

**Nothing decodes.** Keep the code inside the preview, fill about a third of the
frame, and hold still for a second. In QR mode the shutter freezes the frame and
decodes it, which is more forgiving for distant codes.

**Downloads fail.** Rollie writes to `/var/mobile/Media/Rollie/Downloads`; if
that isn't writable it falls back to the Camera app's Documents folder. Check
Settings → Wi-Fi if the link needs the network.

---

## Repository layout

```
control                   dpkg metadata
Makefile                  theos project (TARGET/ARCHS)
rollie/                   tweak sources + filter plist
.github/workflows/        CI: build, verify, publish .deb + Cydia repo
scripts/                  repo generator, package verifier, CI helper
dist/                     built .deb
docs/                     Cydia repo (GitHub Pages)
```

The screenshot in the original request is a mockup of the iOS camera UI; the
4S-accurate mode set and every drawn element here follow the real iOS 7 camera
metrics (Helvetica Neue, 12.5 pt letter-spaced mode labels, `#FFD60A` accent,
66 pt ring shutter, 30 pt translucent pills).
