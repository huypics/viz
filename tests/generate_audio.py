"""Generate Viz-original, deterministic PCM assets. Run from the project root."""
import math, random, wave
from pathlib import Path

RATE = 22050
OUT = Path('Viz/AudioAssets')
OUT.mkdir(parents=True, exist_ok=True)

def save(name, seconds, sample):
    n = int(seconds * RATE)
    pcm = bytearray()
    for i in range(n):
        t = i / RATE
        value = max(-0.9, min(0.9, sample(t, seconds)))
        pcm.extend(int(value * 32767).to_bytes(2, 'little', signed=True))
    with wave.open(str(OUT / (name + '.wav')), 'wb') as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(pcm)

chords = {
    'Chill': ([220, 261.63, 329.63], 72),
    'Travel': ([196, 246.94, 293.66], 112),
    'Cinematic': ([146.83, 220, 293.66], 60),
    'Happy': ([261.63, 329.63, 392], 120),
    'Ambient': ([174.61, 261.63, 349.23], 55),
}
for name, (notes, bpm) in chords.items():
    beat = 60 / bpm
    duration = 8 * beat
    def music(t, total, notes=notes, beat=beat, name=name):
        phase = (t % beat) / beat
        pad = sum(math.sin(2 * math.pi * f * t) * (0.10 + 0.02 * math.sin(2 * math.pi * t / total)) for f in notes)
        note = notes[int(t / beat) % len(notes)] * (2 if name in ('Happy', 'Travel') else 1)
        pluck = 0.16 * math.sin(2 * math.pi * note * t) * math.exp(-7 * phase)
        return (pad + pluck) * min(1, t * 5, (total - t) * 5)
    save('music_' + name.lower(), duration, music)

names = ['pop', 'click', 'whoosh', 'swipe', 'camera', 'notification', 'ding', 'sparkle', 'impact', 'transition', 'beep', 'chime', 'bubble', 'tick', 'rise', 'drop', 'pulse', 'tada', 'soft_hit', 'twinkle']
for index, name in enumerate(names):
    rng = random.Random(1000 + index)
    noise = [rng.uniform(-1, 1) for _ in range(int(RATE * 1.2) + 1)]
    duration = 0.2 + (index % 5) * 0.12
    base = 180 + (index % 9) * 65
    def effect(t, total, index=index, base=base, noise=noise):
        x = t / total
        sweep = base * (1 + (0.7 - x) * (0.4 if index % 2 else -0.3))
        tonal = math.sin(2 * math.pi * (sweep * t + 60 * t * t)) * math.exp(-5 * x)
        sparkle = math.sin(2 * math.pi * base * 2.3 * t) * math.exp(-8 * x)
        hiss = noise[min(len(noise)-1, int(t * RATE))] * math.exp(-12 * x)
        return 0.42 * (tonal + 0.27 * sparkle + (0.4 if index % 3 == 0 else 0.12) * hiss) * min(1, t * 70)
    save('sfx_' + name, duration, effect)
print(f'Generated {len(chords)} music loops and {len(names)} effects')
