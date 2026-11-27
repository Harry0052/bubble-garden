"""Renders every sound in assets/audio for Bubble Garden.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings, no voices), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis. The
four layers, extra soft and calm: tap (interface, planting), success (a
soft pop - a little higher for bigger groups - a petal chime, a bloom),
"failure" (only a gentle boop for a group that's too small) and ambience (a
slow, airy garden tune).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 65  # F4
fx = ak.SFX(key=KEY, voice="marimba", scale="major")
hi = ak.SFX(key=KEY + 12, voice="kalimba", scale="major")
low = ak.SFX(key=KEY - 12, voice="pluck", scale="major")
bell = ak.SFX(key=KEY + 12, voice="bell", scale="major")
squeak = ak.SFX(key=KEY + 12, voice="kalimba", scale="major")

SOUNDS = {
    "tap": (low.tap(), dict(loud_db=-24)),
    "back": (low.back(), dict(loud_db=-24)),
    "toggle_on": (low.toggle(True), dict(loud_db=-24, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-24, max_len=0.25)),
    "boop": (low.boing(), dict(loud_db=-28, max_len=0.3)),
    "pop": (hi.pop(4), dict(loud_db=-22, max_len=0.3, verb=0.1)),
    "chime": (bell.chime(2), dict(loud_db=-22, max_len=1.0, verb=0.3)),
    "plant": (low.drop(), dict(loud_db=-22, max_len=0.35)),
    "swish": (squeak.zip(), dict(loud_db=-26, max_len=0.4)),
    "bloom": (bell.win(), dict(loud_db=-20, verb=0.35)),
}

THEME = dict(
    bpm=72, root=53, mode="major", bars=16, seed=2323, prog=[0, 3, 5, 4, 0, 3, 1, 4],
    reverb=dict(decay=0.9, bright=0.55, wet_db=-15), peak_db=-7.0,
    tracks=[
        dict(type="pad", gain=-31, send=0.35, kw=dict(cutoff=1300.0)),
        dict(type="bass", pattern="bounce", gain=-18),
        dict(type="arp", inst="xylo", pattern="sparse", gain=-24, oct=1, send=0.2),
        dict(type="melody", inst="kalimba", style="sing", gain=-20, oct=1, send=0.25),
        dict(type="drums", pattern="half", gain=-34),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    print("theme", ak.stats(song))


if __name__ == "__main__":
    main()
