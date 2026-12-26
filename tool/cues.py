#!/usr/bin/env python3
"""Rhubarb mouth cues for the narration clips, one chunk at a time.

Rhubarb runs at about 1.4x realtime on one core, so a three minute clip is a
four minute job and a single command cannot hold it. This tool cuts each clip
into 45 second chunks, keeps every finished chunk on disk, and merges a clip
only when all of its chunks are done. Run it with a time budget as often as
you like; it always picks up where the last run stopped.

    python3 tool/cues.py --budget 100

State: assets/cues/state.json. Chunks: assets/cues/.work/. Finished cue
files: assets/cues/<clip>.json.
"""
import argparse, json, os, subprocess, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = '/workspace/hams-pages/audio'
OUT = os.path.join(ROOT, 'assets', 'cues')
WORK = os.path.join(OUT, '.work')
STATE = os.path.join(OUT, 'state.json')
RHUBARB = '/tmp/rhubarb/Rhubarb-Lip-Sync-1.13.0-Linux/rhubarb'
FFMPEG = '/opt/instinct/media/bin/ffmpeg'
FFPROBE = '/opt/instinct/media/bin/ffprobe'
CHUNK = 45.0

# Only the two Arabic voices are wanted for now: they are the ones the app
# plays by default, and the other ten combinations are twenty hours of CPU
# for a look nobody has approved yet.
VOICES = ['ar-karim', 'ar-mariam']


def clips():
    names = [f[:-4] for f in os.listdir(AUDIO)
             if f.endswith('.m4a') and f.rsplit('-', 1)[0] in VOICES]
    return sorted(names, key=lambda n: (VOICES.index(n.rsplit('-', 1)[0]), n))


def load_state():
    return json.load(open(STATE)) if os.path.exists(STATE) else {}


def save_state(state):
    os.makedirs(OUT, exist_ok=True)
    tmp = STATE + '.tmp'
    json.dump(state, open(tmp, 'w'), indent=1, sort_keys=True)
    os.replace(tmp, STATE)


def duration(path):
    out = subprocess.run([FFPROBE, '-v', 'error', '-show_entries',
                          'format=duration', '-of', 'csv=p=0', path],
                         capture_output=True, text=True).stdout.strip()
    return float(out or 0)


def run_chunk(clip, index, start):
    wav = os.path.join(WORK, f'{clip}-{index}.wav')
    js = os.path.join(WORK, f'{clip}-{index}.json')
    subprocess.run([FFMPEG, '-y', '-ss', str(start), '-t', str(CHUNK),
                    '-i', os.path.join(AUDIO, clip + '.m4a'),
                    '-ar', '16000', '-ac', '1', wav, '-loglevel', 'error'],
                   check=True)
    subprocess.run([RHUBARB, '-f', 'json', '-o', js, wav],
                   check=True, capture_output=True)
    os.remove(wav)
    return js


def merge(clip, count, out_path):
    cues = []
    for index in range(count):
        start = index * CHUNK
        data = json.load(open(os.path.join(WORK, f'{clip}-{index}.json')))
        for cue in data['mouthCues']:
            cues.append({'start': round(cue['start'] + start, 3),
                         'end': round(cue['end'] + start, 3),
                         'value': cue['value']})
    json.dump({'clip': clip, 'chunker': 'rhubarb-1.13.0', 'mouthCues': cues},
              open(out_path, 'w'), indent=0)
    return len(cues)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--budget', type=float, default=100.0)
    args = ap.parse_args()
    os.makedirs(WORK, exist_ok=True)
    state = load_state()
    started = time.time()
    for clip in clips():
        entry = state.setdefault(clip, {})
        if entry.get('done'):
            continue
        dur = entry.get('duration') or duration(os.path.join(AUDIO, clip + '.m4a'))
        entry['duration'] = dur
        count = max(1, int(-(-dur // CHUNK)))
        done = entry.setdefault('chunks', [])
        for index in range(count):
            if index in done:
                continue
            if time.time() - started > args.budget:
                save_state(state)
                finished = sum(1 for e in state.values() if e.get('done'))
                print(f'budget reached; next {clip} chunk {index}; {finished} clips done')
                return
            run_chunk(clip, index, index * CHUNK)
            done.append(index)
            save_state(state)
        cues = merge(clip, count, os.path.join(OUT, clip + '.json'))
        entry['done'] = True
        entry['cues'] = cues
        save_state(state)
        print(f'{clip}: {count} chunks, {cues} cues')
    print('all clips done')


if __name__ == '__main__':
    main()
