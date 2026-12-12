#!/usr/bin/env bash
#
# Builds a Cydia-installable APT repository inside ./repo from the .deb in
# ./packages. Point Cydia at https://<user>.github.io/<repo>/ (or any static
# host serving ./repo) and Rollie shows up as a normal package.
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEB_DIR="$ROOT/packages"
REPO_DIR="$ROOT/repo"
DEBS_OUT="$REPO_DIR/debs"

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
	control="$(dpkg-deb -f "$deb")"
	{
		echo "$control"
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

cat > "$REPO_DIR/index.html" <<EOF
<!doctype html>
<html>
<head><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Rollie - Cydia repo</title>
<style>body{font:16px -apple-system,Helvetica Neue,sans-serif;margin:0;padding:32px;background:#0b0b0c;color:#f2f2f7}
code{background:#1c1c1e;padding:3px 6px;border-radius:6px}</style></head>
<body>
<h1>Rollie</h1>
<p>QR &amp; barcode scanning for the iOS 7 Camera.</p>
<p>Add this URL as a Cydia source:<br><code>$(printf '%s' "${REPO_URL:-https://example.github.io/rollie/}")</code></p>
<p>Package: <code>com.rollie.camqr</code></p>
</body>
</html>
EOF

echo "Repo written to $REPO_DIR"
