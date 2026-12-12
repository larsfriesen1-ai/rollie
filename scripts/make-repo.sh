#!/usr/bin/env bash
#
# Builds a Cydia-installable APT repository in ./docs from the .deb in
# ./packages. Enable GitHub Pages for this repository (branch: main,
# folder: /docs) and the source URL becomes:
#
#     https://<user>.github.io/<repo>/
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEB_DIR="$ROOT/packages"
REPO_DIR="$ROOT/docs"
DEBS_OUT="$REPO_DIR/debs"
REPO_URL="${REPO_URL:-https://example.github.io/rollie/}"

mkdir -p "$DEBS_OUT"
rm -f "$REPO_DIR"/Packages "$REPO_DIR"/Packages.gz "$REPO_DIR"/Packages.bz2 "$REPO_DIR"/Release

shopt -s nullglob
debs=("$DEB_DIR"/*.deb)
if [ ${#debs[@]} -eq 0 ]; then
	echo "No .deb found in $DEB_DIR - run 'make package' first." >&2
	exit 1
fi

touch "$REPO_DIR/Packages"

for deb in "${debs[@]}"; do
	cp -f "$deb" "$DEBS_OUT/"
	name="$(basename "$deb")"
	{
		dpkg-deb -f "$deb"
		echo "Filename: debs/$name"
		echo "Size: $(stat -c %s "$deb")"
		echo "MD5sum: $(md5sum "$deb" | cut -d' ' -f1)"
		echo "SHA1: $(sha1sum "$deb" | cut -d' ' -f1)"
		echo "SHA256: $(sha256sum "$deb" | cut -d' ' -f1)"
		echo
	} >> "$REPO_DIR/Packages"
done

gzip -kf "$REPO_DIR/Packages"
bzip2 -kf "$REPO_DIR/Packages"

cat > "$REPO_DIR/Release" <<EOF
Origin: Rollie
Label: Rollie
Suite: stable
Version: 1.0
Codename: ios
Architectures: iphoneos-arm
Components: main
Description: Rollie - QR scanning for the iOS 7 Camera
EOF

DEB_NAME="$(basename "${debs[0]}")"
DEB_SIZE="$(du -h "${debs[0]}" | cut -f1)"

cat > "$REPO_DIR/index.html" <<EOF
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Rollie &middot; QR scanning for the iOS 7 Camera</title>
<style>
  :root { color-scheme: dark; }
  body { margin: 0; padding: 40px 24px 64px; background: #0b0b0c; color: #f2f2f7;
         font: 17px/1.55 -apple-system, "Helvetica Neue", Helvetica, sans-serif; }
  main { max-width: 620px; margin: 0 auto; }
  h1 { font-size: 34px; letter-spacing: -0.5px; margin: 0 0 6px; }
  p.lede { color: #9a9aa1; margin: 0 0 32px; }
  h2 { font-size: 15px; text-transform: uppercase; letter-spacing: 1px; color: #8e8e93;
      margin: 34px 0 10px; }
  code, pre { background: #1c1c1e; border-radius: 8px; font-family: ui-monospace, Menlo, monospace;
              font-size: 14px; }
  code { padding: 3px 7px; }
  pre { padding: 14px 16px; overflow-x: auto; }
  a { color: #ffd60a; }
  .pill { display: inline-block; background: #ffd60a; color: #111; font-weight: 600;
          padding: 10px 18px; border-radius: 999px; text-decoration: none; }
  ul { padding-left: 20px; }
  li { margin: 4px 0; }
  footer { margin-top: 44px; color: #6e6e73; font-size: 13px; }
</style>
</head>
<body>
<main>
  <h1>Rollie</h1>
  <p class="lede">QR &amp; barcode scanning built into the iOS 7 Camera &mdash; drawn to look exactly like
  the stock camera chrome. iPhone 4S, iOS 7.1.2, armv7.</p>

  <p><a class="pill" href="debs/$DEB_NAME">Download $DEB_NAME ($DEB_SIZE)</a></p>

  <h2>Add as a Cydia source</h2>
  <p>Open Cydia &rarr; Sources &rarr; Edit &rarr; Add, and enter:</p>
  <pre>$REPO_URL</pre>
  <p>Then install <strong>Rollie</strong> from the Rollie repo. Respring when Cydia asks.</p>

  <h2>Or install the file directly</h2>
  <pre>scp $DEB_NAME root@iphone:/var/root/
ssh root@iphone
dpkg -i /var/root/$DEB_NAME
killall -9 Camera</pre>
  <p>On the device you can also open the .deb in Filza or iFile and tap <em>Installer</em>.</p>

  <h2>Using it</h2>
  <ul>
    <li>Open the stock <strong>Camera</strong> and tap the small <strong>QR pill</strong> next to the flash
        button (or two-finger double-tap anywhere).</li>
    <li>The <strong>QR</strong> mode in the mode dial scans live; <strong>Photo/Square</strong> take real photos.</li>
    <li>Swipe down, or use the chevron panel &rarr; <em>Close Rollie</em>, to go back to the stock camera.</li>
  </ul>

  <footer>Package <code>com.rollie.camqr</code> &middot; Repo generated from the last successful build.</footer>
</main>
</body>
</html>
EOF

echo "Cydia repo written to $REPO_DIR (source URL: $REPO_URL)"
