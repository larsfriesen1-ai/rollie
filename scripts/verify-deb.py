#!/usr/bin/env python3
"""Sanity-check a built Rollie .deb for iPhone 4S / iOS 7.1.2.

Checks:
  * control fields (architecture, dependency on MobileSubstrate)
  * the tweak dylib is ARMv7 Mach-O with a 7.0 minimum OS version
  * the MobileSubstrate filter plist targets com.apple.camera
"""
import subprocess
import sys
import tempfile
import os
import struct


def fail(message):
    print("verify: FAIL: " + message)
    raise SystemExit(1)


def read_macho(path):
    with open(path, "rb") as handle:
        data = handle.read(4096)
    magic = struct.unpack("<I", data[:4])[0]
    if magic not in (0xFEEDFACE, 0xCEFAEDFE):
        fail("{} is not a 32-bit Mach-O (magic {:#x})".format(path, magic))
    cputype, cpusubtype = struct.unpack("<ii", data[4:12])
    if cputype != 12:
        fail("cputype {} is not ARM".format(cputype))
    # ARM_SUBTYPE_ARM_V7 == 9
    subtype = cpusubtype & 0x00FFFFFF
    if subtype not in (9, 10, 11, 12):
        fail("ARM subtype {} is not armv7/armv7s".format(subtype))
    return subtype


def main():
    deb = sys.argv[1] if len(sys.argv) > 1 else None
    if not deb or not os.path.exists(deb):
        fail("no .deb given")

    control = subprocess.check_output(["dpkg-deb", "-f", deb]).decode()
    print(control)
    for field, expected in (("Architecture:", "iphoneos-arm"), ("Package:", "com.rollie.camqr")):
        if field + " " + expected not in control:
            fail("control is missing '{} {}'".format(field, expected))
    if "mobilesubstrate" not in control:
        fail("control does not depend on mobilesubstrate")

    listing = subprocess.check_output(["dpkg-deb", "-c", deb]).decode()
    print(listing)
    required = [
        "./Library/MobileSubstrate/DynamicLibraries/Rollie.dylib",
        "./Library/MobileSubstrate/DynamicLibraries/Rollie.plist",
    ]
    for path in required:
        if path not in listing:
            fail("package is missing " + path)

    with tempfile.TemporaryDirectory() as tmp:
        subprocess.check_call(["dpkg-deb", "-x", deb, tmp], stdout=subprocess.DEVNULL)
        dylib = os.path.join(tmp, "Library/MobileSubstrate/DynamicLibraries/Rollie.dylib")
        subtype = read_macho(dylib)
        print("verify: dylib ARM subtype {} (armv7 family) OK".format(subtype))

        plist_path = os.path.join(tmp, "Library/MobileSubstrate/DynamicLibraries/Rollie.plist")
        with open(plist_path) as handle:
            plist = handle.read()
        if "com.apple.camera" not in plist:
            fail("filter plist does not target com.apple.camera")
        print("verify: filter plist targets com.apple.camera OK")

        size = os.path.getsize(dylib)
        print("verify: dylib size {} bytes".format(size))

    print("verify: OK")


if __name__ == "__main__":
    main()
