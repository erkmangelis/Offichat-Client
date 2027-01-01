#!/usr/bin/env python3
"""Makes every sound in assets/sounds/. Needs NumPy. Run it from the repository root: python3 tools/make_sounds.py

Everything is computed here, so there are no recordings and no licences to keep track of. The notes come from
one scale (C major without F and B), so that sounds which overlap still fit together.
"""
import wave
from pathlib import Path

import numpy as np

FOLDER = Path(__file__).resolve().parent.parent / "assets" / "sounds"
RATE = 44100
NOTES = {name: 12 * octave + step for octave in range(3, 8) for name, step in {
    f"C{octave}": 0, f"D{octave}": 2, f"E{octave}": 4, f"G{octave}": 7, f"A{octave}": 9}.items()}
# The same noise every time, so that running this again changes no files.
random = np.random.default_rng(1)


def hertz(note):
    return 440.0 * 2 ** ((NOTES[note] - NOTES["A4"]) / 12) if isinstance(note, str) else note


def seconds(duration):
    return np.arange(int(duration * RATE)) / RATE


def fade(length, attack, decay):
    """Rises for attack seconds and then dies away. After decay seconds about a third is left."""
    t = np.arange(length) / RATE
    return np.minimum(t / attack, 1.0) * np.exp(-np.maximum(t - attack, 0.0) / decay)


def glide(start, end, duration, decay, attack=0.004, curve=1.0):
    """A plain tone that goes from one pitch to another."""
    t = seconds(duration)
    pitch = hertz(start) + (hertz(end) - hertz(start)) * (t / duration) ** curve
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * fade(len(t), attack, decay)


def marimba(note, duration=0.5, decay=0.11):
    """A soft wooden bar: most of the sounds are made of these."""
    t = seconds(duration)
    pitch = hertz(note)
    return (
        np.sin(2 * np.pi * pitch * t) * fade(len(t), 0.003, decay)
        + 0.28 * np.sin(2 * np.pi * pitch * 3.93 * t) * fade(len(t), 0.001, decay * 0.25)
        + 0.10 * np.sin(2 * np.pi * pitch * 9.2 * t) * fade(len(t), 0.001, decay * 0.08))


def bell(note, duration=0.9, decay=0.28):
    t = seconds(duration)
    pitch = hertz(note)
    return sum(
        part * np.sin(2 * np.pi * pitch * ratio * t) * fade(len(t), 0.004, decay * length)
        for ratio, part, length in ((1.0, 1.0, 1.0), (2.0, 0.35, 0.6), (3.01, 0.18, 0.4), (5.4, 0.06, 0.15)))


def noise(duration, low, high, attack, decay):
    """Only the part of the noise between two pitches, in hertz."""
    length = int(duration * RATE)
    spectrum = np.fft.rfft(random.standard_normal(length))
    pitch = np.fft.rfftfreq(length, 1 / RATE)
    spectrum *= 1 / (1 + (low / np.maximum(pitch, 1.0)) ** 4) / (1 + (pitch / high) ** 4)
    sound = np.fft.irfft(spectrum, length)
    return sound / np.abs(sound).max() * fade(length, attack, decay)


def thud(pitch, duration=0.2, decay=0.04):
    """Something heavy and soft."""
    return glide(pitch * 1.6, pitch, duration, decay, 0.002, 0.3)


def wood(pitch):
    """Knuckles on a door, or a piece on a board."""
    return mix(
        thud(pitch, 0.16, 0.028), (0.0, 0.5, glide(pitch * 2.7, pitch * 2.6, 0.08, 0.012, 0.001)),
        (0.0, 0.35, noise(0.05, 700, 3000, 0.001, 0.006)))


def mix(*parts):
    """Each part is a sound, or (when it starts, how loud it is, the sound)."""
    parts = [part if isinstance(part, tuple) else (0.0, 1.0, part) for part in parts]
    result = np.zeros(max(int(start * RATE) + len(sound) for start, _, sound in parts))
    for start, volume, sound in parts:
        at = int(start * RATE)
        result[at:at + len(sound)] += volume * sound
    return result


def tune(play, *notes, step=0.09, **options):
    """One note after the other."""
    return mix(*((i * step, 1.0, play(note, **options)) for i, note in enumerate(notes)))


def save(name, sound, peak):
    """peak is how loud it is next to the others, from 0 to 1."""
    sound = sound / np.abs(sound).max() * peak
    # Nothing may stop suddenly, or it clicks.
    tail = min(len(sound), int(0.02 * RATE))
    sound[-tail:] *= np.linspace(1, 0, tail)
    # What nobody hears at the end only makes the file larger.
    heard = np.nonzero(np.abs(sound) > 0.0015)[0][-1] + 1
    with wave.open(str(FOLDER / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound[:heard] * 32767).astype("<i2").tobytes())


def make_office():
    # Small speakers play no deep sounds, so none of these may have only a thud.
    for i, pitch in enumerate((95, 84, 104)):
        save(f"step_{i + 1}", mix(
            (0.0, 0.5, thud(pitch, 0.1, 0.018)), (0.002, 1.0, noise(0.08, 350, 1500, 0.003, 0.014))), 0.30)
    save("sit", mix(
        (0.0, 0.6, thud(80, 0.2, 0.05)), (0.0, 1.0, noise(0.3, 250, 1300, 0.03, 0.07)),
        (0.07, 0.10, glide(310, 250, 0.12, 0.05, 0.02))), 0.34)
    save("stand", mix(
        (0.0, 0.6, noise(0.22, 300, 1500, 0.04, 0.05)), (0.02, 0.12, glide(240, 320, 0.12, 0.05, 0.02)),
        (0.1, 0.5, thud(100, 0.1, 0.02))), 0.24)
    # The handle, the hinges, and the door against the frame.
    handle = mix(0.5 * wood(900), (0.05, 0.4, wood(700)))
    save("door_open", mix(
        handle, (0.08, 0.35, noise(0.35, 250, 900, 0.1, 0.1)), (0.30, 0.5, marimba("G5")), (0.40, 0.5, marimba("C6"))),
        0.40)
    save("door_close", mix(
        (0.0, 0.35, noise(0.3, 250, 900, 0.14, 0.06)), (0.2, 1.0, thud(75, 0.25, 0.06)),
        (0.2, 0.4, noise(0.12, 200, 1800, 0.001, 0.02)), (0.25, 0.25, wood(800)),
        (0.34, 0.4, marimba("E5")), (0.44, 0.4, marimba("C5"))), 0.40)
    save("knock", mix((0.0, 1.0, wood(210)), (0.17, 0.85, wood(205)), (0.34, 1.0, wood(215))), 0.75)
    save("hand_up", glide("G4", "G5", 0.22, 0.12, 0.02), 0.32)


def make_emotes():
    save("emote_wave", mix(
        (0.0, 0.9, glide("E5", "A5", 0.13, 0.08, 0.01)), (0.14, 1.0, glide("E5", "A5", 0.2, 0.09, 0.01))), 0.36)
    save("emote_heart", mix(
        (0.0, 1.0, thud(70, 0.2, 0.05)), (0.16, 0.8, thud(62, 0.25, 0.06)),
        (0.16, 0.5, bell("C5")), (0.20, 0.45, bell("E5")), (0.24, 0.45, bell("G5"))), 0.45)
    save("emote_laugh", mix(*(
        (i * 0.095, volume, glide(pitch, pitch * 0.78, 0.085, 0.05, 0.008))
        for i, (pitch, volume) in enumerate(((760, 0.8), (860, 1.0), (800, 0.9), (700, 0.7))))), 0.34)
    save("emote_thumbsUp", mix(wood(420), (0.07, 0.8, marimba("G5")), (0.15, 0.9, marimba("C6"))), 0.42)
    save("emote_question", mix(
        (0.0, 0.7, glide("D5", "D5", 0.1, 0.06, 0.01)), (0.12, 1.0, glide("E5", "C6", 0.28, 0.13, 0.015, 1.8))), 0.34)
    # Poured into a cup that gets full, and then the spoon.
    pour = noise(0.55, 500, 2600, 0.08, 0.35) * 0.5 + glide(380, 820, 0.55, 0.35, 0.1) * 0.15
    save("emote_coffee", mix(
        (0.0, 0.6, pour), (0.56, 0.5, bell(2350, 0.4, 0.07)), (0.68, 0.35, bell(2600, 0.4, 0.06))), 0.36)


def make_messages():
    save("chat_in", tune(marimba, "E5", "A5", step=0.07), 0.45)
    save("chat_out", glide("C5", "A5", 0.07, 0.035, 0.004), 0.20)
    save("chat_office", marimba("G5"), 0.36)
    save("whisper", mix((0.0, 0.8, bell("A5", 0.6, 0.12)), (0.10, 1.0, bell("E6", 0.8, 0.16))), 0.42)
    save("error", tune(marimba, "E4", "C4", step=0.12, decay=0.09), 0.50)
    save("success", tune(marimba, "C5", "G5", step=0.1), 0.45)
    save("announce", mix((0.0, 1.0, bell("E5", 1.2, 0.4)), (0.38, 1.0, bell("C5", 1.5, 0.5))), 0.60)


def make_voice():
    ring = tune(marimba, "C5", "E5", "G5", "C6", "G5", "E5", step=0.12, decay=0.16)
    save("ring", mix((0.0, 1.0, ring), (0.84, 0.9, ring)), 0.75)
    save("calling", mix((0.0, 1.0, bell("E5", 0.7, 0.2)), (0.22, 0.8, bell("E5", 0.7, 0.2))), 0.30)
    save("call_start", tune(marimba, "G4", "C5", "E5", step=0.08), 0.48)
    save("call_end", tune(marimba, "E5", "C5", "G4", step=0.09), 0.48)
    save("voice_join", tune(marimba, "C5", "E5", step=0.08), 0.42)
    save("voice_leave", tune(marimba, "E5", "C5", step=0.08), 0.42)
    save("microphone_on", glide("G4", "D5", 0.09, 0.05, 0.005), 0.34)
    save("microphone_off", glide("D5", "G4", 0.09, 0.05, 0.005), 0.34)


def make_games():
    save("place", wood(330), 0.48)
    save("drop", mix(
        (0.0, 0.3, noise(0.14, 400, 1800, 0.05, 0.05)), (0.13, 1.0, wood(260)), (0.21, 0.4, wood(260)),
        (0.26, 0.15, wood(260))), 0.50)
    save("pong_bat", glide(480, 470, 0.07, 0.035, 0.002), 0.36)
    save("pong_wall", glide(300, 295, 0.05, 0.025, 0.002), 0.26)
    save("pong_point", tune(marimba, "D5", "A4", step=0.1), 0.45)
    save("game_start", mix(
        (0.0, 0.8, marimba("G4")), (0.14, 0.8, marimba("G4")), (0.28, 1.0, marimba("G5", 0.8, 0.2))), 0.50)
    save("game_turn", marimba("A5"), 0.42)
    save("game_win", mix(
        (0.0, 0.9, marimba("C5")), (0.1, 0.9, marimba("E5")), (0.2, 0.9, marimba("G5")),
        (0.32, 0.8, bell("C6", 1.2, 0.35)), (0.32, 0.4, bell("E5", 1.2, 0.35)), (0.32, 0.4, bell("G5", 1.2, 0.35))), 0.60)
    save("game_lose", mix(
        (0.0, 0.9, marimba("E4", decay=0.14)), (0.16, 0.9, marimba("D4", decay=0.14)),
        (0.32, 1.0, glide("C4", "A3", 0.5, 0.2, 0.01))), 0.50)
    save("game_draw", tune(marimba, "D5", "D5", step=0.13), 0.45)
    save("game_right", tune(marimba, "E5", "G5", "C6", step=0.06), 0.45)
    save("tagged", mix((0.0, 1.0, thud(160, 0.14, 0.04)), (0.04, 0.8, glide("C5", "C6", 0.18, 0.09, 0.005, 0.5))), 0.55)
    save("tick", wood(1100), 0.26)
    save("hands_reveal", mix((0.0, 0.7, wood(240)), (0.13, 0.8, wood(240)), (0.26, 1.0, wood(360))), 0.50)


def make_interface():
    save("click", glide(1150, 850, 0.03, 0.009, 0.001), 0.16)
    save("wheel", mix((0.0, 0.5, noise(0.12, 600, 2500, 0.03, 0.03)), (0.0, 1.0, glide(420, 640, 0.1, 0.05, 0.01))), 0.20)


if __name__ == "__main__":
    FOLDER.mkdir(parents=True, exist_ok=True)
    make_office()
    make_emotes()
    make_messages()
    make_voice()
    make_games()
    make_interface()
