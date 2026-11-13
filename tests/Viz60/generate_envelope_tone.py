#!/usr/bin/env python3
"""Generate the synthetic mono 2 kHz, 0.2-amplitude PCM fixture used by AudioEnvelopeIntegration."""
import math
import struct
import sys
import wave

if len(sys.argv) != 2:
    raise SystemExit('Usage: generate_envelope_tone.py output.wav')
with wave.open(sys.argv[1], 'wb') as output:
    output.setnchannels(1)
    output.setsampwidth(2)
    output.setframerate(48000)
    output.writeframes(b''.join(struct.pack('<h', round(32767 * .2 * math.sin(2 * math.pi * 2000 * i / 48000))) for i in range(120000)))
