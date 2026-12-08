#!/usr/bin/env python3
"""Original procedural LUMO sounds; no inputs besides oscillator parameters."""
import array
import math
from pathlib import Path
import subprocess
import sys
import wave

SR = 22050
TAU = math.tau
def write(outfile, length, fn):
    with wave.open(str(outfile), "wb") as w:
        w.setparams((1, 2, SR, 0, "NONE", "not compressed"))
        samples = array.array("h", (round(32767 * max(-1, min(1, fn(i / SR)))) for i in range(round(SR * length))))
        if sys.byteorder != "little":
            samples.byteswap()
        w.writeframes(samples.tobytes())

def pad(t):  # Dmaj9, two very slow, seamless swells and a restrained glass shimmer
    v = 0.0
    for i, (f, gain) in enumerate([(55, .08), (82.4166666667,.09), (110,.10), (138.5833333333,.052),
                                   (164.8333333333,.049), (207.6666666667,.024), (247,.018)]):
        f = round(f * 12) / 12
        level = .66 + .24 * math.cos(TAU * t / 12 + i * .79) + .09 * math.cos(TAU * t / 6 + i * .4)
        v += gain * level * math.sin(TAU*f*t + i*.59)
        v += gain * .09 * level * math.sin(TAU*(f*2+.25)*t + i*.73)
    return v

def thrust(t):
    env = .85 + .08 * math.sin(TAU*2*t) + .06 * math.sin(TAU*5*t)
    low = .195 * math.sin(TAU*43*t+.15*math.sin(TAU*4*t)) + .07*math.sin(TAU*86*t)
    # A quiet, periodic broadband texture rather than a racing-engine recording.
    grain = sum(math.sin(TAU*(95+23*i)*t+(i*.771)**2) for i in range(1,25)) * .007
    return env*(low + grain)

def nav(t):
    env = math.sin(math.pi * t / .32) ** 2 * math.exp(-2.2 * t)
    return env * (.22 * math.sin(TAU * 523.25*t) + .07 * math.sin(TAU*659.25*t))

def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True,exist_ok=True)
    for name,length,fn in [("orbit_pad",12,pad),("cabin_thrust",1,thrust),("nav_chime",.32,nav)]:
        wav = out/(name+".wav")
        write(wav,length,fn)
        if name == "cabin_thrust":  # PCM preserves the exact periodic seam.
            continue
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(wav),"-map_metadata","-1","-c:a","libvorbis","-q:a","5",str(out/(name+".ogg"))],check=True)
        wav.unlink()

if __name__ == "__main__":
    main()
