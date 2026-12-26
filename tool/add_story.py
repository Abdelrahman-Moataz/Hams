#!/usr/bin/env python3
"""Add a story to Hams in one command.

It takes the text (a file or stdin), a title, a language, a theme and a voice,
and does the whole job: the narration, the loudness envelope the narrator's
mouth reads, the story entry, the clip entry for both the web and the app
index, and the story pages. Nothing is written until the audio has been checked
(duration and loudness), so a failed narration cannot leave the app with a
story that does not play.

    python3 tool/add_story.py --lang ar --title "مطر على السطوح" \\
        --text story.txt --voice karim --theme rain

A recorded clip instead of text (the same command, same everything else):

    python3 tool/add_story.py --lang ar --title "..." --voice karim \\
        --theme rain --audio ~/recording.m4a --text story.txt

Narration is not wired yet: until the voice decision is made, a run without
--audio stops before writing anything and says so.
"""
import argparse
import base64
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STORIES = os.path.join(ROOT, 'assets', 'data', 'stories.json')
WEB_INDEX = os.path.join(ROOT, 'assets', 'data', 'index.json')
APP_INDEX = os.path.join(ROOT, 'content', 'index.json')
ENVELOPES = os.path.join(ROOT, 'assets', 'envelopes')
AUDIO = os.environ.get('HAMS_AUDIO_DIR', '/workspace/hams-pages/audio')
SITE = 'https://abdelrahman-moataz.github.io/Hams'
def _tool(name, fallback):
    return shutil.which(name) or fallback


FFMPEG = os.environ.get('FFMPEG') or _tool('ffmpeg', '/opt/instinct/media/bin/ffmpeg')
FFPROBE = os.environ.get('FFPROBE') or _tool('ffprobe', '/opt/instinct/media/bin/ffprobe')
HOP = 0.05
THEMES = {'rain', 'sea', 'desert', 'home', 'travel', 'kids'}


def die(message):
    sys.exit(f'add_story: {message}')


def duration_ms(path):
    out = subprocess.run([FFPROBE, '-v', 'error', '-show_entries',
                          'format=duration', '-of', 'csv=p=0', path],
                         check=True, capture_output=True, text=True).stdout
    return int(float(out.strip()) * 1000)


def to_m4a(src, dst):
    """Every phone plays AAC in an m4a container, and nothing else is certain."""
    subprocess.run([FFMPEG, '-nostdin', '-y', '-loglevel', 'error', '-i', src,
                    '-c:a', 'aac', '-b:a', '24k', '-ar', '24000', '-ac', '1',
                    '-movflags', '+faststart', dst], check=True)


def envelope(path):
    """One byte per 50 ms of RMS: what the painted mouth opens on."""
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as tmp:
        wav = tmp.name
    try:
        subprocess.run([FFMPEG, '-y', '-i', path, '-ar', '16000', '-ac', '1',
                        wav, '-loglevel', 'error'], check=True)
        w = wave.open(wav)
        rate, frames = w.getframerate(), w.getnframes()
        import array
        data = array.array('h')
        data.frombytes(w.readframes(frames))
        w.close()
    finally:
        os.unlink(wav)
    hop = int(rate * HOP)
    levels = bytearray()
    total = 0.0
    for i in range(0, frames - hop, hop):
        chunk = data[i:i + hop]
        rms = (sum(v * v for v in chunk) / len(chunk)) ** .5 / 32768.0
        total += rms
        levels.append(min(255, int(rms * 255 * 4)))
    mean = total / max(1, len(levels))
    return bytes(levels), mean


# The exact Gemini speakers the six voices were made from on 15 December, with
# the delivery each was given, recovered from the generation session.
VOICE_IDS = {
    'karim': 'Achird', 'youssef': 'Sadaltager', 'adam': 'Enceladus',
    'salma': 'Achernar', 'nour': 'Sulafat', 'mariam': 'Gacrux',
}
VOICE_STYLE = {
    'karim': 'friendly and warm, a friend reading to you at the edge of the bed',
    'youssef': 'deep storyteller-uncle, grounded, long relaxed pauses',
    'adam': 'very close microphone, quiet and breathy, almost tired, as if not to wake the house',
    'salma': 'soft and very quiet, a lullaby in speech',
    'nour': 'warm and reassuring, a small smile that fades into calm',
    'mariam': 'mature and settled, a woman telling a story she knows by heart',
}
GEMINI = ('https://generativelanguage.googleapis.com/v1beta/models/'
          'gemini-3.8-flash-tts:generateContent')
# A request carries one transcript; long stories go in pieces and are joined.
CHUNK = 1400


def _say(piece, speaker, style, key):
    """One Gemini TTS request, retried once: returns raw PCM bytes."""
    body = json.dumps({
        'contents': [{'parts': [{'text': f'Read this aloud. {style}.\n\n{piece}'}]}],
        'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
                'voiceConfig': {'prebuiltVoiceConfig': {'voiceName': speaker}},
            },
        },
    }).encode()
    last = None
    for attempt in (1, 2):
        req = urllib.request.Request(GEMINI, data=body, method='POST',
                                     headers={'x-goog-api-key': key,
                                              'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=180) as res:
                out = json.load(res)
            part = out['candidates'][0]['content']['parts'][0]['inlineData']['data']
            return base64.b64decode(part)
        except urllib.error.HTTPError as e:
            last = f'HTTP {e.code}: {e.read()[:200].decode("utf-8", "replace")}'
            if e.code in (400, 401, 403):
                break
        except Exception as e:  # network, timeout, odd shape
            last = repr(e)
        time.sleep(3 * attempt)
    die(f'the narration request failed ({last})')


def narrate(text, voice, lang, dst):
    """Generate `dst` in `voice` from `text`, through Gemini TTS."""
    key = os.environ.get('GEMINI_API_KEY')
    if not key:
        die('no GEMINI_API_KEY in the environment, so there is nothing to narrate '
            'with. Pass --audio with a recorded clip, or set the key.')
    speaker, style = VOICE_IDS[voice], VOICE_STYLE[voice]
    print(f'narrate: {voice} -> {speaker}, {style}', flush=True)
    pieces, current = [], ''
    for para in text.split('\n\n'):
        if current and len(current) + len(para) + 2 > CHUNK:
            pieces.append(current)
            current = para
        else:
            current = f'{current}\n\n{para}'.strip()
    if current:
        pieces.append(current)
    pcm = b''.join(_say(piece, speaker, style, key) for piece in pieces)
    raw = dst + '.pcm'
    open(raw, 'wb').write(pcm)
    try:
        # 24 kHz mono 16-bit is what the TTS model returns.
        subprocess.run([FFMPEG, '-nostdin', '-y', '-loglevel', 'error',
                        '-f', 's16le', '-ar', '24000', '-ac', '1', '-i', raw,
                        '-c:a', 'aac', '-b:a', '24k', '-ar', '24000', '-ac', '1',
                        '-movflags', '+faststart', dst], check=True)
    finally:
        os.unlink(raw)


def main():
    p = argparse.ArgumentParser(description='Add one story to Hams.')
    p.add_argument('--lang', required=True, choices=['ar', 'en'])
    p.add_argument('--title', required=True)
    p.add_argument('--theme', required=True, choices=sorted(THEMES))
    p.add_argument('--voice', required=True)
    p.add_argument('--text', help='story text file (UTF-8, blank line between paragraphs)')
    p.add_argument('--audio', help='recorded narration instead of generating one')
    p.add_argument('--no-pages', action='store_true', help='skip regenerating story pages')
    args = p.parse_args()

    catalog = json.load(open(STORIES, encoding='utf-8'))
    voices = {v['id']: v for v in json.load(open(WEB_INDEX, encoding='utf-8'))['voices']}
    if args.voice not in voices or voices[args.voice].get('source') == 'device_tts':
        die(f'unknown voice {args.voice!r}; voices are: '
            + ', '.join(sorted(k for k, v in voices.items() if v.get('source') != 'device_tts')))

    paragraphs = []
    if args.text:
        raw = sys.stdin.read() if args.text == '-' else open(args.text, encoding='utf-8').read()
        paragraphs = [b.strip() for b in raw.replace('\r\n', '\n').split('\n\n') if b.strip()]
    if not paragraphs:
        die('no story text: pass --text <file> (or --text - to read stdin)')
    text = '\n\n'.join(paragraphs)

    existing = catalog['languages'][args.lang]
    number = max(int(s['id'].rsplit('-', 1)[1]) for s in existing) + 1
    if number > 99:
        die('the id space for this language is full (99 stories)')
    sid = f'{args.lang}-{number:02d}'
    clip = f'{args.lang}-{args.voice}-{number:02d}'
    target = os.path.join(AUDIO, clip + '.m4a')
    if os.path.exists(target):
        die(f'{target} already exists; refusing to overwrite an existing clip')

    os.makedirs(AUDIO, exist_ok=True)
    staged = os.path.join(AUDIO, clip + '.staged.m4a')
    if args.audio:
        to_m4a(args.audio, staged)
    else:
        narrate(text, args.voice, args.lang, staged)

    # Nothing below is written until the clip proves it is a real narration.
    ms = duration_ms(staged)
    if ms < 30000:
        os.unlink(staged)
        die(f'the clip is {ms} ms, too short to be a story; nothing was written')
    levels, mean = envelope(staged)
    if mean < 0.004 or len(levels) < 600:
        os.unlink(staged)
        die(f'the clip is silent (mean level {mean:.5f}); nothing was written')
    os.replace(staged, target)
    blob = open(target, 'rb').read()
    entry = {
        'path': clip + '.m4a',
        'url': f'{SITE}/audio/{clip}.m4a',
        'bytes': len(blob),
        'sha256': hashlib.sha256(blob).hexdigest(),
        'duration_ms': ms,
        'kind': 'story',
    }

    story = {
        'id': sid,
        'lang': args.lang,
        'theme': args.theme,
        'title': args.title,
        'minutes': max(1, round(ms / 60000)),
        'words': len(text.split()),
        'paragraphs': paragraphs,
    }
    existing.append(story)
    os.makedirs(ENVELOPES, exist_ok=True)
    open(os.path.join(ENVELOPES, clip + '.env'), 'wb').write(levels)
    with open(STORIES, 'w', encoding='utf-8') as f:
        json.dump(catalog, f, ensure_ascii=False, indent=1)
        f.write('\n')

    for path in (WEB_INDEX, APP_INDEX):
        index = json.load(open(path, encoding='utf-8'))
        index['clips'] = [c for c in index['clips'] if c['path'] != entry['path']]
        index['clips'].append(entry)
        # The app reads its story list from the index, not from stories.json,
        # so the story has to land in both or it never shows up.
        listed = index.setdefault('languages', {}).setdefault(args.lang, [])
        listed[:] = [s for s in listed if s['id'] != sid] + [story]
        index['version'] = int(index.get('version', 0)) + 1
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(index, f, ensure_ascii=False, indent=1)
            f.write('\n')

    if not args.no_pages:
        subprocess.run([sys.executable, os.path.join(ROOT, 'tool', 'story_pages.py'),
                        WEB_INDEX, os.path.join(ROOT, 'build', 'web'),
                        SITE], check=True)

    print(f'story  {sid}  {args.title}')
    print(f'clip   {entry["path"]}  {entry["bytes"]} bytes  '
          f'{ms / 1000:.1f} s  envelope {len(levels)} levels')
    print(f'page   {SITE}/stories/{sid}/')
    print(f'share  {args.title} — {SITE}/stories/{sid}/')


if __name__ == '__main__':
    main()
