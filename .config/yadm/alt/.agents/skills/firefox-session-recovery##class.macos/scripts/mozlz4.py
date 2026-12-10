#!/usr/bin/env python3
"""Decode/encode Firefox's mozlz4 files (sessionstore*.jsonlz4, *.baklz4, search.json.mozlz4, ...).

Usage (run on COPIES, never on a live profile's files):
    python3 -I mozlz4.py decode IN.jsonlz4 OUT.json
    python3 -I mozlz4.py encode IN.json  OUT.jsonlz4

Pure Python, no dependencies. `encode` writes a valid but uncompressed (literal-only) LZ4 block:
bigger on disk than Firefox's own output, and Firefox reads it fine.
"""
import struct, sys

MAGIC = b"mozLz40\0"


def lz4_block_decode(src: bytes) -> bytes:
    dst = bytearray()
    i, n = 0, len(src)
    while i < n:
        token = src[i]; i += 1
        lit = token >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1; lit += b
                if b != 255: break
        dst += src[i:i + lit]; i += lit
        if i >= n: break
        offset = src[i] | (src[i + 1] << 8); i += 2
        mlen = token & 15
        if mlen == 15:
            while True:
                b = src[i]; i += 1; mlen += b
                if b != 255: break
        mlen += 4
        start = len(dst) - offset
        for k in range(mlen): dst.append(dst[start + k])
    return bytes(dst)


def lz4_literal_block(data: bytes) -> bytes:
    n = len(data); out = bytearray([min(n, 15) << 4])
    if n >= 15:
        r = n - 15
        while r >= 255: out.append(255); r -= 255
        out.append(r)
    return bytes(out) + data


def decode_file(path: str) -> bytes:
    raw = open(path, "rb").read()
    if raw[:8] != MAGIC: raise ValueError(f"{path}: not a mozlz4 file (magic={raw[:8]!r})")
    size = struct.unpack("<I", raw[8:12])[0]
    out = lz4_block_decode(raw[12:])
    if len(out) != size: raise ValueError(f"{path}: size mismatch {len(out)} != {size}")
    return out


def encode_to_file(data: bytes, path: str) -> None:
    open(path, "wb").write(MAGIC + struct.pack("<I", len(data)) + lz4_literal_block(data))


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] not in ("decode", "encode"):
        sys.exit(__doc__)
    cmd, src, dst = sys.argv[1:]
    if cmd == "decode":
        data = decode_file(src); open(dst, "wb").write(data); print(f"{src} -> {dst} ({len(data)} bytes)")
    else:
        data = open(src, "rb").read(); encode_to_file(data, dst); print(f"{src} -> {dst} ({len(data)} bytes JSON)")
