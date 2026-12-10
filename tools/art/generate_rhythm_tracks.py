#!/usr/bin/env python3
"""Rhythm Party – eigene Musik zu jedem Notenbild (nur numpy + ffmpeg).

Jedes Stück wird für jede Schwierigkeit einzeln gerendert: Die Melodie
erklingt genau dort, wo das Notenbild eine Note hat. Bahn 0 ist der tiefste,
Bahn 3 der höchste Ton des laufenden Akkords; lange Töne werden gehalten,
Wischer gleiten zur Nachbarbahn, Sternnoten bekommen Glanz und einen Ruf.

Alles ist Eigenbau: PolyBLEP-Sägezahn, FM-Glocke, Formant-Ruf, 808-Bass,
Rausch-Schlagwerk, Faltungshall aus eigener Impulsantwort. Keine Samples,
keine Aufnahmen, keine fremden Melodien. Fester Seed, reproduzierbar.

Aufruf:  python3 tools/art/generate_rhythm_tracks.py [--only ID] [--measure]
Danach die OGG-Dateien in Godot neu importieren.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import subprocess
from pathlib import Path

import numpy as np

SR = 32000
TAU = 2 * math.pi
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'audio' / 'rhythm'
TARGET_LUFS = -15.0

# Muss mit scripts/creative/rhythm_state.gd übereinstimmen; die Regression
# scripts/tests/rhythm_music_regression.gd vergleicht jede Notenzeit.
PHRASES = [
    ([0, 1, 2, 3, 1, 0, 2, 2, 1, 3], [1, 1, 1, 1, 2, 1, 1, 2, 1, 1]),
    ([0, 1, 2, 1, 2, 3, 2, 1, 0, 1], [1, 1, 2, 1, 2, 2, 1, 2, 2, 1]),
    ([3, 1, 2, 0, 2, 3, 1, 0, 2, 1], [1, 2, 1, 1, 2, 1, 2, 2, 1, 1]),
    ([1, 1, 2, 2, 3, 2, 0, 3, 2, 0], [2, 1, 2, 1, 2, 2, 1, 2, 1, 2]),
]
SPACING = [2.0, 1.5, 1.0]

# Akkorde als (Grundton MIDI, Dur?) je Takt; Stil steuert Schlagwerk und Klang.
SONGS = [
    dict(id='sternentanz', bpm=96, style='pop', lead='pluck',
         chords=[(60, True), (67, True), (69, False), (65, True)]),
    dict(id='wolkenwalzer', bpm=108, style='future', lead='square',
         chords=[(65, True), (62, False), (70, True), (60, True)]),
    dict(id='funkelreise', bpm=120, style='dance', lead='saw',
         chords=[(64, False), (60, True), (67, True), (62, True)]),
    dict(id='mondfunkeln', bpm=88, style='trap', lead='bell',
         chords=[(57, False), (65, True), (62, False), (64, True)]),
]


def chart(index: int, difficulty: int) -> list[dict]:
    lanes, gaps = PHRASES[index]
    spacing = SPACING[difficulty]
    beat, notes = 4.0, []
    for i in range(40):
        kind = {4: 'hold', 7: 'slide', 9: 'star'}.get(i % 10, 'tap')
        lane = lanes[i % 10]
        if index != 0 and (i // 10) % 2 == 1:
            lane = 3 - lane
        gap = gaps[i % 10] * spacing
        length = min(1.0, gap * 0.55) if kind in ('hold', 'slide') else 0.0
        notes.append(dict(beat=beat, lane=lane, kind=kind, length=length,
                          target=lane + 1 if lane < 3 else lane - 1))
        beat += gap
    return notes


# ── Bausteine ──────────────────────────────────────────────────────────────

def hz(midi):
    return 440.0 * 2 ** ((np.asarray(midi, dtype=float) - 69) / 12)


def nsamp(seconds: float) -> int:
    return max(1, int(round(seconds * SR)))


def tax(n: int) -> np.ndarray:
    return np.arange(n) / SR


def fft_filter(x, low=None, high=None, order=2):
    n = x.shape[-1]
    spec = np.fft.rfft(x, axis=-1)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    gain = np.ones_like(freqs)
    if high is not None:
        gain *= 1 / np.sqrt(1 + (freqs / max(high, 1.0)) ** (2 * order))
    if low is not None:
        gain *= 1 / np.sqrt(1 + (max(low, 1.0) / np.maximum(freqs, 1e-3)) ** (2 * order))
    return np.fft.irfft(spec * gain, n=n, axis=-1)


def fade(x, attack=0.002, release=0.01):
    n = len(x)
    a, r = min(n // 2, nsamp(attack)), min(n // 2, nsamp(release))
    y = x.copy()
    y[:a] *= np.linspace(0, 1, a)
    y[n - r:] *= np.linspace(1, 0, r)
    return y


def blep_saw(freq, n, phase0=0.0):
    """Bandbegrenzter Sägezahn; freq darf ein Verlauf sein."""
    dt = np.broadcast_to(np.asarray(freq, dtype=float) / SR, (n,))
    p = (phase0 + np.cumsum(dt)) % 1.0
    y = 2 * p - 1
    lo = p < dt
    x = p[lo] / dt[lo]
    y[lo] -= x + x - x * x - 1
    hi = p > 1 - dt
    x = (p[hi] - 1) / dt[hi]
    y[hi] -= x * x + x + x + 1
    return y


def supersaw(midi, n, rng, voices=5, detune=0.011):
    f = hz(midi)
    left, right = np.zeros(n), np.zeros(n)
    for v in range(voices):
        spread = (v - (voices - 1) / 2) / max(1, (voices - 1) / 2)
        s = blep_saw(f * (1 + detune * spread), n, rng.uniform())
        pan = 0.5 + 0.42 * spread
        left += s * math.cos(pan * math.pi / 2)
        right += s * math.sin(pan * math.pi / 2)
    return left / voices, right / voices


def kick(rng, hard=True):
    n = nsamp(0.42)
    t = tax(n)
    f = 54 + (150 if hard else 95) * np.exp(-t * 38)
    body = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t * 12)
    click = fft_filter(rng.standard_normal(n), None, 3500) * np.exp(-t * 320) * 0.3
    return fade(np.tanh((body + click) * 1.6) * 0.9, 0.0004, 0.03)


def clap(rng):
    n = nsamp(0.34)
    t = tax(n)
    src = fft_filter(rng.standard_normal(n), 900, 6000)
    env = sum(np.where(t >= s, np.exp(-np.maximum(t - s, 0) * 150), 0)
              for s in (0.0, 0.012, 0.024))
    env = env + np.where(t > 0.024, np.exp(-(t - 0.024) * 15) * 0.55, 0)
    return fade(src * env * 0.5, 0.0004, 0.04)


def snare(rng):
    n = nsamp(0.3)
    t = tax(n)
    body = np.sin(TAU * (185 + 60 * np.exp(-t * 60)) * t) * np.exp(-t * 26) * 0.55
    hiss = fft_filter(rng.standard_normal(n), 1500, 9000) * np.exp(-t * 19) * 0.6
    return fade(body + hiss, 0.0005, 0.03)


def hat(rng, open_=False):
    n = nsamp(0.36 if open_ else 0.07)
    t = tax(n)
    y = fft_filter(rng.standard_normal(n), 7000, 13500, 3) * np.exp(-t * (10 if open_ else 70))
    return fade(y * 0.3, 0.0004, 0.01)


def crash(rng, seconds=2.2):
    n = nsamp(seconds)
    t = tax(n)
    y = fft_filter(rng.standard_normal(n), 3500, 13000) * np.exp(-t * 2.4)
    return fade(y * 0.34, 0.001, 0.2)


def riser(rng, seconds):
    """Rauschen und Sinus, die bis zum Einsatz ansteigen."""
    n = nsamp(seconds)
    x = np.linspace(0, 1, n)
    noise = rng.standard_normal(n)
    bright = fft_filter(noise, 2500, 12000)
    dark = fft_filter(noise, 400, 2500)
    sweep = np.sin(TAU * np.cumsum(220 * 2 ** (x * 3.2)) / SR) * 0.25
    y = (dark * (1 - x) + bright * x) * 0.3 + sweep
    return fade(y * x ** 2.2, 0.01, 0.004)


def impact(rng):
    n = nsamp(1.6)
    t = tax(n)
    boom = np.sin(TAU * np.cumsum(38 + 70 * np.exp(-t * 14)) / SR) * np.exp(-t * 3.2)
    return fade(np.tanh(boom * 1.8) * 0.9 + crash(rng, 1.6) * 0.8, 0.0005, 0.2)


def bass808(midi, seconds, glide_from=None):
    n = nsamp(seconds)
    t = tax(n)
    f = np.full(n, float(hz(midi)))
    if glide_from is not None:
        g = np.minimum(1, t / 0.11)
        f = float(hz(glide_from)) * (float(hz(midi)) / float(hz(glide_from))) ** g
    f = f * (1 + 0.5 * np.exp(-t * 45))
    ph = TAU * np.cumsum(f) / SR
    y = (np.sin(ph) + 0.35 * np.sin(2 * ph) * np.exp(-t * 3)) * np.exp(-t * 2.2)
    return fade(np.tanh(y * 2.6) * 0.6, 0.002, 0.05)


def pluck_bass(midi, seconds, rng):
    n = nsamp(seconds)
    t = tax(n)
    y = blep_saw(float(hz(midi)), n, rng.uniform()) * 0.6 + np.sin(TAU * hz(midi) * t)
    y = fft_filter(y, None, 900) * np.exp(-t * 6.5)
    return fade(y * 0.5, 0.002, 0.03)


def hey(rng, midi=67):
    """Kurzer Ruf aus Sägezahn und drei Formanten – kein gesampelter Gesang."""
    n = nsamp(0.26)
    t = tax(n)
    f = hz(midi) * (1 + 0.09 * np.minimum(1, t / 0.05)) * (1 - 0.05 * t / 0.26)
    src = blep_saw(f, n, rng.uniform()) + 0.5 * blep_saw(f * 1.006, n, rng.uniform())
    src += fft_filter(rng.standard_normal(n), 2000, 7000) * 0.12
    voice = sum(fft_filter(src, c * 0.84, c * 1.19, 3) * g
                for c, g in ((560, 1.0), (1850, 0.6), (2650, 0.35)))
    env = np.minimum(1, t / 0.012) * np.exp(-np.maximum(t - 0.11, 0) * 22)
    return fade(voice * env * 1.5, 0.002, 0.02)


def lead_tone(kind, midi_from, midi_to, seconds, rng, bright=1.0):
    """Ein Melodieton; midi_to ≠ midi_from gleitet (Wischer)."""
    hold = seconds > 0.3
    n = nsamp(seconds + (0.5 if hold else 0.38))
    t = tax(n)
    glide = np.clip((t - 0.06) / max(0.05, seconds - 0.1), 0, 1) if midi_to != midi_from else 0.0
    midi = midi_from + (midi_to - midi_from) * glide
    vib = 1 + 0.006 * np.sin(TAU * 5.4 * t) * np.clip((t - 0.18) / 0.2, 0, 1)
    f = hz(midi) * vib
    gate = np.where(t < seconds, 1.0, np.exp(-(t - seconds) * 9.0))
    if kind == 'bell':
        ph = np.cumsum(f) / SR
        mod = np.sin(TAU * ph * 3.01) * (2.2 * np.exp(-t * 5) + 0.5)
        y = np.sin(TAU * ph + mod) + 0.4 * np.sin(TAU * ph * 2 + mod * 0.5)
        env = np.minimum(1, t / 0.002) * (np.exp(-t * (1.6 if hold else 4.2)) * 0.75 + 0.25 * hold)
        y = y * env * gate * 0.5
    elif kind == 'square':
        s = blep_saw(f, n, rng.uniform())
        y = s - blep_saw(f, n, rng.uniform() + 0.5 + 0.12 * np.sin(TAU * 0.9 * t).mean())
        y = y * 0.5 + 0.5 * blep_saw(f * 2.003, n, rng.uniform())
        y = fft_filter(y, None, 5200 * bright)
        env = np.minimum(1, t / 0.004) * (np.exp(-t * (0.9 if hold else 5.0)) * 0.7 + 0.3 * hold)
        y = y * env * gate * 0.55
    elif kind == 'saw':
        y = sum(blep_saw(f * d, n, rng.uniform()) for d in (0.994, 1.0, 1.006)) / 3
        y += 0.35 * blep_saw(f * 2, n, rng.uniform())
        y = fft_filter(y, 180, 6500 * bright)
        env = np.minimum(1, t / 0.006) * (np.exp(-t * (0.7 if hold else 3.6)) * 0.65 + 0.35 * hold)
        y = y * env * gate * 0.6
    else:  # pluck
        s = blep_saw(f, n, rng.uniform()) + blep_saw(f * 1.005, n, rng.uniform())
        dark = fft_filter(s, None, 1400)
        open_ = fft_filter(s, None, 7500 * bright)
        mix = np.exp(-t * (3.0 if hold else 9.0))
        y = open_ * mix + dark * (1 - mix)
        y += 0.5 * np.sin(TAU * np.cumsum(f * 2) / SR) * np.exp(-t * 7)
        env = np.minimum(1, t / 0.002) * (np.exp(-t * (1.2 if hold else 4.5)) * 0.75 + 0.25 * hold)
        y = y * env * gate * 0.5
    return fade(y, 0.001, 0.05)


def sparkle(midi, rng):
    n = nsamp(0.9)
    t = tax(n)
    y = np.zeros(n)
    for k, step in enumerate((12, 19, 24, 31)):
        start = k * 0.045
        s = np.maximum(t - start, 0)
        y += np.where(t >= start, np.sin(TAU * hz(midi + step) * s) * np.exp(-s * 7), 0) * 0.22
    return fade(y, 0.001, 0.1)


class Mix:
    def __init__(self, seconds: float):
        self.n = nsamp(seconds)
        self.bus = {name: np.zeros((2, self.n)) for name in ('drums', 'bass', 'pad', 'lead', 'fx')}

    def add(self, bus, seconds, sig, gain=1.0, pan=0.0):
        start = int(round(seconds * SR))
        if start >= self.n or start < 0:
            return
        if sig.ndim == 1:
            angle = (pan + 1) * math.pi / 4
            sig = np.stack([sig * math.cos(angle) * 1.4142, sig * math.sin(angle) * 1.4142])
        end = min(self.n, start + sig.shape[1])
        self.bus[bus][:, start:end] += sig[:, :end - start] * gain


def reverb(x, rng, seconds=1.3, wet=0.2):
    n = nsamp(seconds)
    t = tax(n)
    out = np.zeros_like(x)
    for ch in range(2):
        ir = fft_filter(rng.standard_normal(n), 300, 7000) * np.exp(-t * 4.2)
        ir[:nsamp(0.012)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        size = x.shape[1] + n
        out[ch] = np.fft.irfft(np.fft.rfft(x[ch], size) * np.fft.rfft(ir, size), size)[:x.shape[1]]
    return x + out * wet


def ping_pong(x, delay_seconds, feedback=0.36, taps=4):
    out = x.copy()
    d = nsamp(delay_seconds)
    for k in range(1, taps + 1):
        if k * d >= x.shape[1]:
            break
        src = x[::-1] if k % 2 else x
        out[:, k * d:] += src[:, :x.shape[1] - k * d] * feedback ** k
    return out


# ── Arrangement ────────────────────────────────────────────────────────────

def render(index: int, difficulty: int) -> tuple[np.ndarray, list[dict], float]:
    song = SONGS[index]
    rng = np.random.default_rng(20261210 + index * 10 + difficulty)
    beat = 60.0 / song['bpm']
    notes = chart(index, difficulty)
    end_beat = notes[-1]['beat']
    duration = end_beat * beat + 2.5
    mix = Mix(duration + 1.0)
    sec = lambda b: b * beat
    style, chords = song['style'], song['chords']
    bounds = [notes[10]['beat'], notes[20]['beat'], notes[30]['beat']]

    def section(b: float) -> str:
        if b < 4:
            return 'intro'
        return 'ABCD'[sum(b >= x for x in bounds)]

    def chord_at(b: float):
        return chords[int(max(0, b - 4) // 4) % 4]

    def triad(root, major):
        return [root, root + (4 if major else 3), root + 7]

    K, KS, C, S, H, HO = kick(rng), kick(rng, hard=False), clap(rng), snare(rng), hat(rng), hat(rng, True)
    kick_times: list[float] = []

    def put_kick(b, gain=1.0, soft=False):
        mix.add('drums', sec(b), KS if soft else K, gain)
        kick_times.append(sec(b))

    # Einzählen: vier Klicks, Anstieg, heller Auftakt.
    for b in range(4):
        mix.add('drums', sec(b), HO if b == 3 else H, 0.9, -0.2 + 0.13 * b)
    mix.add('fx', 0.0, riser(rng, sec(4)), 0.55)
    mix.add('fx', sec(4), crash(rng), 0.6)

    # Schlagwerk je Schlag.
    last = int(math.floor(end_beat))
    for b in range(4, last + 1):
        if b >= end_beat:
            break
        part = section(b)
        full = part in 'BD'
        quiet = part == 'C'
        in_bar = (b - 4) % 4
        if style == 'dance':
            if not quiet or in_bar == 0:
                put_kick(b)
            if in_bar in (1, 3) and not quiet:
                mix.add('drums', sec(b), C, 0.9)
            mix.add('drums', sec(b + 0.5), HO if full else H, 0.75, 0.25)
            if full:
                for q in (0.25, 0.75):
                    mix.add('drums', sec(b + q), H, 0.45, -0.3)
        elif style == 'trap':
            if in_bar == 0 or (in_bar == 2 and not quiet and b % 8 >= 4):
                put_kick(b)
            if in_bar == 1 and full:
                put_kick(b + 0.5, 0.85)
            if in_bar == 2:
                mix.add('drums', sec(b), S if quiet else C, 0.95)
                if not quiet:
                    mix.add('drums', sec(b), S, 0.5)
            steps = 4 if full else 2
            for q in range(steps):
                mix.add('drums', sec(b + q / steps), H, 0.6 if q % 2 == 0 else 0.4, 0.3 if q % 2 else -0.2)
            if full and in_bar == 3:  # Triolen-Wirbel
                for q in range(6):
                    mix.add('drums', sec(b + 0.5 + q / 12), H, 0.3 + 0.05 * q, 0.1)
        elif style == 'future':
            if in_bar == 0 or (in_bar == 2 and full) or (in_bar == 1 and full and b % 8 >= 4):
                put_kick(b + (0.5 if in_bar == 1 else 0))
            if in_bar == 2:
                mix.add('drums', sec(b), C, 0.95)
                mix.add('drums', sec(b), S, 0.45 if not quiet else 0.2)
            for q in (0.0, 0.5):
                mix.add('drums', sec(b + q), H, 0.55 if q == 0 else 0.4, 0.25)
            if full and in_bar == 3:
                mix.add('drums', sec(b + 0.75), H, 0.5, -0.25)
        else:  # pop
            if in_bar in (0, 2) and not (quiet and in_bar == 2):
                put_kick(b)
            if in_bar == 1 and full:
                put_kick(b + 0.5, 0.8, soft=True)
            if in_bar in (1, 3):
                mix.add('drums', sec(b), C if not quiet else H, 0.9)
            for q in (0.0, 0.5):
                mix.add('drums', sec(b + q), HO if (full and q == 0.5 and in_bar == 3) else H,
                        0.55 if q == 0 else 0.42, 0.22)

    # Aufbau vor jedem Abschnitt B und D: Wirbel und Anstieg; Becken beim Einsatz.
    for k, edge in enumerate(bounds):
        if k == 1:  # Übergang in die ruhige Strecke
            mix.add('fx', sec(edge), crash(rng, 1.4), 0.35)
            continue
        span = min(4.0, edge - 4.0)
        mix.add('fx', sec(edge - span), riser(rng, sec(span)), 0.6)
        steps = int(span * 4)
        for q in range(steps):
            if q >= steps // 2 or q % 2 == 0:
                mix.add('drums', sec(edge - span + q / 4), S, 0.25 + 0.55 * q / steps)
        mix.add('fx', sec(edge), impact(rng), 0.7)
        mix.add('fx', sec(edge), hey(rng, 67 if k == 0 else 72), 0.6, 0.15)

    # Bass und Akkorde je Takt.
    bar = 4.0
    b = 4.0
    previous_root = None
    while b < end_beat:
        root, major = chord_at(b)
        part = section(b)
        full = part in 'BD'
        low = 36 + root % 12  # C2 bis H2: auch auf kleinen Lautsprechern hörbar
        length = min(bar, end_beat - b)
        if style in ('trap', 'future'):
            mix.add('bass', sec(b), bass808(low, sec(min(length, 3.2)), previous_root), 1.0 if part != 'C' else 0.7)
            if full and length >= 3.5:
                mix.add('bass', sec(b + 2.5), bass808(low + 7, sec(1.2), low), 0.8)
        else:
            pattern = [0.5, 1.5, 2.5, 3.5] if style == 'dance' else [0, 1.5, 2, 3.5]
            if part == 'C':
                pattern = [0, 2]
            for off in pattern:
                if b + off < end_beat:
                    mix.add('bass', sec(b + off), pluck_bass(low + (12 if off == 3.5 else 0), sec(0.9), rng), 1.0)
        previous_root = low
        tones = triad(root, major)
        n = nsamp(sec(length))
        t = tax(n)
        if full:
            l, r = np.zeros(n), np.zeros(n)
            for tone in tones + [tones[0] + 12]:
                a, c = supersaw(tone, n, rng)
                l, r = l + a, r + c
            pad = np.stack([l, r]) * 0.16
            if style == 'future':  # Achtel-Pumpen
                pad *= 0.35 + 0.65 * (1 - np.exp(-((t / beat * 2) % 1.0) * 5))
            pad = fft_filter(pad, 220, 7000)
        else:
            l, r = np.zeros(n), np.zeros(n)
            for tone in tones:
                a, c = supersaw(tone, n, rng, voices=3, detune=0.006)
                l, r = l + a, r + c
            cutoff = 1500 if part == 'A' else 2300
            pad = fft_filter(np.stack([l, r]), 200, cutoff) * 0.2
            if part == 'A':  # gezupfte Achtel statt Fläche
                pad *= np.exp(-((t / beat * 2) % 1.0) * 3.2)
        pad[:, :nsamp(0.004)] *= np.linspace(0, 1, nsamp(0.004))
        pad[:, -nsamp(0.02):] *= np.linspace(1, 0, nsamp(0.02))
        mix.add('pad', sec(b), pad)
        if part == 'C':  # Arpeggio in der ruhigen Strecke
            for q in range(int(length * 2)):
                tone = (tones + [tones[1] + 12])[q % 4] + 12
                mix.add('pad', sec(b + q / 2), lead_tone('bell', tone, tone, 0.12, rng), 0.28,
                        0.5 if q % 2 else -0.5)
        b += bar

    # Vorspiel: gedämpfter erster Akkord, der sich öffnet.
    n = nsamp(sec(4))
    l, r = np.zeros(n), np.zeros(n)
    for tone in triad(*chords[0]):
        a, c = supersaw(tone, n, rng, voices=3, detune=0.006)
        l, r = l + a, r + c
    raw = np.stack([l, r])
    x = np.linspace(0, 1, n)
    mix.add('pad', 0.0, (fft_filter(raw, 200, 700) * (1 - x) + fft_filter(raw, 200, 4200) * x) * 0.2 * x ** 0.6)

    # Melodie: genau die Noten des Notenbilds.
    bright = 1.25 if difficulty == 2 else 1.0
    for i, note in enumerate(notes):
        root, major = chord_at(note['beat'])
        ladder = triad(root, major) + [root + 12]
        base = 12 if root <= 62 else 0
        pitch = ladder[note['lane']] + base
        target = ladder[note['target']] + base if note['kind'] == 'slide' else pitch
        hold = sec(note['length']) if note['kind'] in ('hold', 'slide') else 0.16
        loud = 1.0 if section(note['beat']) in 'BD' else 0.85
        tone = lead_tone(song['lead'], pitch, target, hold, rng, bright)
        mix.add('lead', sec(note['beat']), tone, loud, (note['lane'] - 1.5) * 0.16)
        if section(note['beat']) == 'D':  # Oktave obendrauf im Finale
            mix.add('lead', sec(note['beat']), lead_tone('bell', pitch + 12, target + 12, hold, rng), 0.3)
        if note['kind'] == 'star':
            mix.add('lead', sec(note['beat']), sparkle(pitch, rng), 0.8)
            mix.add('fx', sec(note['beat']), hey(rng, pitch if pitch < 76 else pitch - 12), 0.5, -0.15)
            mix.add('fx', sec(note['beat']), crash(rng, 1.2), 0.3)

    # Schluss: letzter Ton, Einschlag, Akkord klingt aus.
    final = triad(*chords[0])
    n = nsamp(2.4)
    l, r = np.zeros(n), np.zeros(n)
    for tone in final + [final[0] + 12]:
        a, c = supersaw(tone, n, rng)
        l, r = l + a, r + c
    tail = fft_filter(np.stack([l, r]), 200, 6000) * 0.2 * np.exp(-tax(n) * 1.5)
    mix.add('pad', sec(end_beat), tail)
    mix.add('fx', sec(end_beat), impact(rng), 0.85)
    put_kick(end_beat)
    low = 36 + final[0] % 12
    mix.add('bass', sec(end_beat), bass808(low, 2.2), 0.9)

    # Pumpen: Fläche und Bass weichen jeder Bassdrum aus.
    t = tax(mix.n)
    duck = np.zeros(mix.n)
    for when in kick_times:
        start = int(when * SR)
        length = min(mix.n - start, nsamp(0.4))
        if length > 0:
            duck[start:start + length] = np.maximum(duck[start:start + length], np.exp(-tax(length) * 9.5))
    mix.bus['pad'] *= 1 - 0.72 * duck
    mix.bus['bass'] *= 1 - 0.45 * duck

    lead = ping_pong(mix.bus['lead'], beat * 0.75, 0.3, 3)
    lead = reverb(lead, rng, 1.2, 0.2)
    drums = reverb(mix.bus['drums'], rng, 0.5, 0.06)
    fx = reverb(mix.bus['fx'], rng, 1.6, 0.25)
    bass = fft_filter(mix.bus['bass'], 48, 2500, 3)
    bass = np.stack([bass.mean(0)] * 2)  # Bass bleibt in der Mitte
    out = drums * 0.95 + bass * 0.6 + mix.bus['pad'] * 1.05 + lead * 1.3 + fx * 0.7
    out = fft_filter(out, 40, 14500)
    out = out - 0.3 * fft_filter(out, 6000, None)  # Höhen etwas zähmen
    out = np.tanh(out * 1.15) / math.tanh(1.15)
    release = nsamp(0.6)
    out[:, -release:] *= np.linspace(1, 0, release) ** 2
    return out / max(1e-9, np.abs(out).max()) * 0.89, notes, duration


# ── Ausgabe ────────────────────────────────────────────────────────────────

def encode(path: Path, audio: np.ndarray, gain_db: float = 0.0) -> None:
    data = (audio * 10 ** (gain_db / 20)).T.astype('<f4').tobytes()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', 'pipe:0',
                    '-c:a', 'libvorbis', '-q:a', '3', '-map_metadata', '-1', '-fflags', '+bitexact',
                    '-flags:a', '+bitexact', str(path)], input=data, check=True)


def loudness(path: Path) -> tuple[float, float]:
    res = subprocess.run(['ffmpeg', '-nostats', '-i', str(path), '-af', 'ebur128=peak=true', '-f', 'null', '-'],
                         capture_output=True, text=True)
    text = res.stderr[res.stderr.rfind('Summary:'):]
    integrated = float(text.split('I:')[1].split('LUFS')[0])
    peak = float(text.split('Peak:')[1].split('dBFS')[0])
    return integrated, peak


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--only', nargs='*')
    parser.add_argument('--measure', action='store_true')
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    manifest_path = OUT / 'manifest.json'
    manifest = json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    tracks = manifest.get('tracks', {})
    for index, song in enumerate(SONGS):
        if args.only and song['id'] not in args.only:
            continue
        for difficulty in range(3):
            name = f"{song['id']}_{difficulty}"
            path = OUT / f'{name}.ogg'
            if not args.measure:
                audio, notes, duration = render(index, difficulty)
                encode(path, audio)
                integrated, _ = loudness(path)
                gain = min(TARGET_LUFS - integrated, 0.0)
                if gain < -0.2:
                    encode(path, audio, gain)
                beat = 60.0 / song['bpm']
                tracks[name] = dict(
                    song=song['id'], difficulty=difficulty, bpm=song['bpm'], style=song['style'],
                    duration=round(duration, 6),
                    note_times=[round(n['beat'] * beat, 6) for n in notes],
                    note_lanes=[n['lane'] for n in notes])
            integrated, peak = loudness(path)
            tracks[name].update(
                lufs=integrated, true_peak_dbfs=peak, bytes=path.stat().st_size,
                sha256=hashlib.sha256(path.read_bytes()).hexdigest())
            print(f'{name}: {tracks[name]["duration"]:.1f} s, {integrated:.1f} LUFS, '
                  f'{peak:.1f} dBTP, {path.stat().st_size / 1024:.0f} KiB', flush=True)
    manifest = dict(
        generator='tools/art/generate_rhythm_tracks.py', sample_rate=SR, seed=20261210,
        note='Eigene Synthese, keine Samples oder fremden Melodien. Nicht abgehört; nur gemessen.',
        tracks=dict(sorted(tracks.items())))
    manifest_path.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + '\n')


if __name__ == '__main__':
    main()
