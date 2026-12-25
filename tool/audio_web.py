#!/usr/bin/env python3
"""Build the m4a copies of the story clips for the web deploy.

The app plays AAC in an m4a container everywhere: it is the one format every
phone decodes, including iPhone and the browsers inside apps like Telegram,
and GitHub's release storage serves files as generic downloads that Safari
refuses to play. The m4a files live next to the site, not in the app bundle.

Usage: python3 tool/audio_web.py <output-dir>

Reads assets/data/index.json for the clip list, downloads each clip from the
release URL it records, and writes <name>.m4a at 24 kHz mono, 24 kbps.
"""
import concurrent.futures as futures
import hashlib
import json
import pathlib
import subprocess
import sys
import urllib.request

BITRATE = '24k'
RATE = '24000'


def fetch(job):
    url, name, out = job
    raw = urllib.request.urlopen(url, timeout=120).read()
    if hashlib.sha256(raw).hexdigest() != name[1]:
        raise SystemExit(f'checksum mismatch for {name[0]}')
    src = out / (name[0] + '.src')
    src.write_bytes(raw)
    m4a = out / (name[0] + '.m4a')
    subprocess.run(['ffmpeg', '-nostdin', '-y', '-loglevel', 'error', '-i',
                    str(src), '-c:a', 'aac', '-b:a', BITRATE, '-ar', RATE,
                    '-ac', '1', '-movflags', '+faststart', str(m4a)],
                   check=True)
    src.unlink()
    return name[0]


def main():
    out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else 'build/audio-web')
    out.mkdir(parents=True, exist_ok=True)
    index = json.loads(pathlib.Path('assets/data/index.json').read_text())
    jobs = []
    for clip in index['clips']:
        name = clip['path'][:-4]
        m4a = out / (name + '.m4a')
        if m4a.exists():
            continue
        jobs.append((clip['url'], (name, clip['sha256']), out))
    print(f'{len(jobs)} clips to build into {out}')
    with futures.ThreadPoolExecutor(max_workers=8) as pool:
        for name in pool.map(fetch, jobs):
            print(name, flush=True)


if __name__ == '__main__':
    main()
