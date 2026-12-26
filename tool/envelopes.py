#!/usr/bin/env python3
"""Loudness envelopes for the narration clips.

One byte per 50 ms of RMS, which is all the narrator's mouth needs: it opens
on voiced sound, closes through pauses, and picks its shape from how loud the
moment is. A three minute clip is 3.8 KB raw, about 2.7 KB gzipped, and two
seconds of work, against four and a half minutes for phoneme timing.

    python3 tool/envelopes.py [clip ...]
"""
import array, gzip, math, os, subprocess, sys, wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = '/workspace/hams-pages/audio'
OUT = os.path.join(ROOT, 'assets', 'envelopes')
FFMPEG = '/opt/instinct/media/bin/ffmpeg'
HOP = 0.05


def envelope(clip):
    wav = f'/tmp/env-{clip}.wav'
    subprocess.run([FFMPEG, '-y', '-i', os.path.join(AUDIO, clip + '.m4a'),
                    '-ar', '16000', '-ac', '1', wav, '-loglevel', 'error'],
                   check=True)
    w = wave.open(wav)
    sr = w.getframerate()
    frames = w.getnframes()
    data = array.array('h')
    data.frombytes(w.readframes(frames))
    w.close()
    os.remove(wav)
    hop = int(sr * HOP)
    levels = bytearray()
    for i in range(0, frames - hop, hop):
        chunk = data[i:i + hop]
        rms = math.sqrt(sum(v * v for v in chunk) / len(chunk)) / 32768.0
        levels.append(min(255, int(rms * 255 * 4)))
    return bytes(levels)


def main():
    os.makedirs(OUT, exist_ok=True)
    clips = sys.argv[1:]
    if not clips:
        clips = sorted(f[:-4] for f in os.listdir(AUDIO) if f.endswith('.m4a'))
    for clip in clips:
        data = envelope(clip)
        path = os.path.join(OUT, clip + '.env')
        open(path, 'wb').write(gzip.compress(data, 9))
        print(f'{clip}: {len(data)} levels, {os.path.getsize(path)} bytes')


if __name__ == '__main__':
    main()
