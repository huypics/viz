#!/usr/bin/env python3
"""Generate a tiny GIF whose second frame changes only the left half."""
import pathlib
import struct
import sys

if len(sys.argv) not in (2, 3):
    raise SystemExit('Usage: generate_delta_gif.py output.gif [repeat-count]')
output = pathlib.Path(sys.argv[1])
repeats = int(sys.argv[2]) if len(sys.argv) == 3 else 0
if not 0 <= repeats <= 65535:
    raise SystemExit('Repeat count must fit the GIF loop extension')
if output.exists():
    raise SystemExit('Refusing to overwrite fixture')

def codes(pixels):
    bits = []
    for value in pixels:
        for code in (4, value):
            bits.extend((code >> i) & 1 for i in range(3))
    bits.extend((5 >> i) & 1 for i in range(3))
    while len(bits) % 8:
        bits.append(0)
    return bytes(sum(bits[j+i] << i for i in range(8)) for j in range(0, len(bits), 8))

def frame(left, top, width, height, color):
    data = codes([color] * (width * height))
    return b'\x21\xf9\x04\x04\x14\x00\x00\x00' + b'\x2c' + struct.pack('<HHHHB', left, top, width, height, 0) + b'\x02' + bytes([len(data)]) + data + b'\x00'

header = b'GIF89a' + struct.pack('<HHBBB', 8, 8, 0x81, 0, 0) + bytes([0,0,0, 255,0,0, 0,255,0, 0,0,255])
loop = b'\x21\xff\x0bNETSCAPE2.0\x03\x01' + struct.pack('<H', repeats) + b'\x00'
output.write_bytes(header + loop + frame(0,0,8,8,1) + frame(0,0,4,8,2) + b'\x3b')
print('PASS generated partial-frame GIF')
