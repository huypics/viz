import math
import struct
import wave

with wave.open('/tmp/viz60-tone.wav', 'wb') as out:
    out.setparams((1, 2, 48000, 0, 'NONE', 'not compressed'))
    out.writeframes(b''.join(struct.pack('<h', int(7000 * math.sin(2 * math.pi * 440 * i / 48000))) for i in range(144000)))
