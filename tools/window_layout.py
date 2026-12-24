#!/usr/bin/env python3
"""Writes the .DS_Store that makes the disk image open as a "drag to Applications" window.

usage: window_layout.py MOUNTED_VOLUME BACKGROUND_FILE

Only build.sh uses this. The app itself does not need Python.

Copyright (C) 2026  the Multisim 14.2 for Mac contributors
GNU General Public License, version 3 or later. See the LICENSE file.
"""
import ctypes
import plistlib
import struct
import sys

WINDOW = (200, 140, 640, 400)  # left, top, width, height
ICONS = {"Multisim 14.2.app": (170, 185), "Applications": (470, 185)}
HIDDEN = {".background": (900, 185), ".DS_Store": (900, 185), ".VolumeIcon.icns": (900, 185), ".fseventsd": (900, 185)}


def alias(path):
    """The classic alias record that Finder stores for a background picture."""
    library = ctypes.CDLL("/System/Library/Frameworks/CoreServices.framework/CoreServices")
    library.GetHandleSize.restype = ctypes.c_long
    library.GetHandleSize.argtypes = [ctypes.c_void_p]
    handle = ctypes.c_void_p()
    is_folder = ctypes.c_ubyte()
    error = library.FSNewAliasFromPath(None, path.encode(), 0, ctypes.byref(handle), ctypes.byref(is_folder))
    if error or not handle:
        sys.exit(f"could not make an alias for {path}: {error}")
    pointer = ctypes.cast(handle, ctypes.POINTER(ctypes.c_void_p)).contents.value
    return ctypes.string_at(pointer, library.GetHandleSize(handle))


def record(name, code, kind, value):
    text = name.encode("utf-16-be")
    data = struct.pack(">I", len(value)) + value if kind == b"blob" else value
    return (name.lower(), code), struct.pack(">I", len(text) // 2) + text + code + kind + data


def ds_store(records):
    """One leaf page of Finder's B-tree inside a minimal buddy allocator."""
    records = [data for _, data in sorted(records)]
    leaf = struct.pack(">II", 0, len(records)) + b"".join(records)
    if len(leaf) > 4096:
        sys.exit("too many records for one page")
    # Where things are: the header at 0, the tree's description at 32, the
    # allocator's bookkeeping at 2048, the page at 4096.
    tree = struct.pack(">5I", 2, 0, len(records), 1, 4096)
    blocks = [2048 | 11, 32 | 5, 4096 | 12]
    info = struct.pack(">II", len(blocks), 0) + struct.pack(">256I", *(blocks + [0] * (256 - len(blocks))))
    info += struct.pack(">I", 1) + b"\x04DSDB" + struct.pack(">I", 1)
    free = {power: [1 << power] for power in range(6, 11)}
    free.update({power: [1 << power] for power in range(13, 31)})
    for power in range(32):
        info += struct.pack(">I", len(free.get(power, []))) + b"".join(struct.pack(">I", at) for at in free.get(power, []))
    heap = bytearray(8192)
    heap[0:32] = b"Bud1" + struct.pack(">III", 2048, 2048, 2048) + bytes.fromhex("0000100c0000008700 00200b00000000".replace(" ", ""))
    heap[32:32 + len(tree)] = tree
    heap[2048:2048 + len(info)] = info
    heap[4096:4096 + len(leaf)] = leaf
    return struct.pack(">I", 1) + bytes(heap)


def main(volume, background):
    left, top, width, height = WINDOW
    window = {
        "ContainerShowSidebar": False, "ShowPathbar": False, "ShowSidebar": False, "ShowStatusBar": False,
        "ShowTabView": False, "ShowToolbar": False, "SidebarWidth": 0,
        # Finder counts the title bar.
        "WindowBounds": "{{%d, %d}, {%d, %d}}" % (left, top, width, height + 28),
    }
    icons = {
        "arrangeBy": "none", "backgroundColorBlue": 1.0, "backgroundColorGreen": 1.0, "backgroundColorRed": 1.0,
        "backgroundType": 2, "backgroundImageAlias": alias(background), "gridOffsetX": 0.0, "gridOffsetY": 0.0,
        "gridSpacing": 100.0, "iconSize": 112.0, "labelOnBottom": True, "showIconPreview": True,
        "showItemInfo": False, "textSize": 13.0, "viewOptionsVersion": 1, "scrollPositionX": 0.0, "scrollPositionY": 0.0,
    }
    records = [
        record(".", b"bwsp", b"blob", plistlib.dumps(window, fmt=plistlib.FMT_BINARY)),
        record(".", b"icvp", b"blob", plistlib.dumps(icons, fmt=plistlib.FMT_BINARY)),
        record(".", b"vSrn", b"long", struct.pack(">I", 1)),
    ]
    for name, (x, y) in {**ICONS, **HIDDEN}.items():
        records.append(record(name, b"Iloc", b"blob", struct.pack(">IIII", x, y, 0xFFFFFFFF, 0xFFFF0000)))
    with open(volume + "/.DS_Store", "wb") as file:
        file.write(ds_store(records))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(*sys.argv[1:])
