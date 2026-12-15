# حكايات — Flutter app

## Screens

<p align="center">
  <img src="docs/screenshots/home-ar.png" alt="The Hams home screen in Arabic: five themes, four stories each, and the narrator row" width="300" />
  &nbsp;&nbsp;&nbsp;
  <img src="docs/screenshots/home-en.png" alt="The Hams home screen in English: the same five themes and the narrator row" width="300" />
</p>

## Reels

<p align="center">
  <a href="docs/reels/hams-rain-30s.mp4"><img src="docs/reels/hams-rain-30s-poster.jpg" alt="A still from the rain and winter reel: the night window and the lamp, with a line of the story on screen" width="180" /></a>
  &nbsp;
  <a href="docs/reels/hams-sea-30s.mp4"><img src="docs/reels/hams-sea-30s-poster.jpg" alt="A still from the sea reel: the moon over the water at night, with a line of المركب اللي بيرجع on screen" width="180" /></a>
  &nbsp;
  <a href="docs/reels/hams-home-30s.mp4"><img src="docs/reels/hams-home-30s-poster.jpg" alt="A still from the home reel: the lamp and the shelf, with a line of الجدة والكنكة on screen" width="180" /></a>
  &nbsp;
  <a href="docs/reels/hams-desert-30s.mp4"><img src="docs/reels/hams-desert-30s-poster.jpg" alt="A still from the desert reel: the dunes under a crescent moon, with a line of A Night in the Desert on screen" width="180" /></a>
</p>

Each reel lands here as it is cut, one still beside the next. Click a still to watch the thirty-second clip with sound.

## How this tree is built

This is not a full Flutter project; it is the part that matters. The platform scaffolding is generated, not hand-written, because hand-written gradle is how builds break.

```
flutter create --org com.hekayat --project-name hekayat --platforms android .
```

Run that in this directory. It fills in `android/`, `ios/` and the generated files, and leaves `lib/`, `assets/` and `pubspec.yaml` alone. Then:

```
flutter pub get
flutter build apk --release
```

## The one edit outside lib/

`just_audio_background` needs the media session wired into Android. After `flutter create`, replace `android/app/src/main/AndroidManifest.xml` with `android/AndroidManifest.patch.xml` from this tree (it is the full file, not a diff), and make sure the activity is `com.ryanheise.audioservice.AudioServiceActivity`, which that file already does.

Without that, audio stops when the screen goes off, which is the one thing this app cannot do.

## Assets

- `assets/data/stories.json`: 40 stories, 20 Arabic in Egyptian colloquial and 20 English, five themes, plus the shared preview paragraph.
- `assets/data/voices.json`: six generated narrators and the device comparison row.

The voices are synthetic, generated from text by a speech model. They are not human recordings, and the app never implies they are: the voice sheet says so in one line above the list. All six voices now carry all forty stories, and the app reads each voice's coverage from the index, so a voice added later with only a preview is labelled "preview only" and cannot be selected until its set exists.
- `assets/data/manifest.json`: the audio index. Empty until the first clips are hosted; the app degrades to "nothing to download yet" rather than crashing.

Audio is never bundled. It downloads on first play and stays in the app's documents directory.

## What is not here yet

- The repository and the audio hosting.

- Anything visual beyond the theme tokens: no icons, no splash art, no fonts bundled (the app falls back to the system serif until `assets/fonts/` is added).

## Browser build

`tool/build_web.sh` builds the same Flutter app for GitHub Pages. It uses `/Hams/` as the base path and hash routes, for example `/Hams/#/story/ar-01`. Narration streams from the GitHub `audio-v1` release on a play tap, and the browser fetches the ambient beds separately. No audio files are bundled in the Pages output. The existing Ogg Opus clips require iOS/iPadOS 18.4 or later in Safari. The publish branch is `gh-pages`, with GitHub Pages configured to serve its root.

The deployment also generates 40 static story pages from the bundled index (20 Arabic and 20 English), plus a story directory and sitemap. The static pages provide full text, a 30-second playback sample, and a share URL carrying the selected narrator. No sound plays until the visitor taps play.

The app bundles one font family, `HamsSans`, with regular (400) and bold (700) faces. It is a DejaVu Sans subset covering Latin, Arabic, Arabic presentation forms and common punctuation, so web (CanvasKit) and Android draw the same connected Arabic shapes instead of relying on fallback fonts. The Bitstream Vera license is in `assets/fonts/LICENSE-DejaVu.txt`.
