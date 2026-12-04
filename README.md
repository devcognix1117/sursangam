# SurSangam

Where voices meet · ಸ್ವರಗಳ ಸಂಗಮ

A karaoke studio that runs in the browser: load a song, turn on karaoke mode, sing along to synced lyrics with voice effects, and record a 9:16 video to save or share.

Live: https://dev-app007.github.io/SurSangam/

## What's new (v8): premium motion
- Cinematic splash with pulse rings, letter-by-letter shimmering headline, multilingual rotating "Sing in …" line, live equalizer.
- Drifting aurora, floating music notes, film grain, cursor glow; cards reveal on scroll, tilt and spotlight under the pointer.
- Shine, ripple and magnetic buttons; sliding tab indicator; spring sheets and toasts; score count-up with confetti for 85+ and on posting.
- All effects pause while recording and respect "reduce motion".

## What's new (v7)
- **Modern look**: cleaner dark theme, glass cards, Plus Jakarta Sans, violet-to-pink gradients, sleeker tab bar.
- **For all of India**: English interface, songs in any language; Kannada-only toggle and content removed, challenge themes are language-neutral.
- **Weekly singing challenge**: a new theme every week (golden-era classics in any language, rain songs, bhajans, 90s hits, folk and more) on the Feed. Tick "Enter this week's challenge" when posting.
- **Leaderboards**: this week's challenge ranking (score, then likes), top singers of the last 7 days, and your personal best scores from this device.
- No database change needed: challenge entries carry a hidden `#SSyyyyWww` tag in the post title.

## What's new (v6)

- **Recordings are saved on your device.** Takes (and their Studio stems) live in IndexedDB, so they survive closing the tab or app. Storage used is shown in Recordings.
- **Notifications.** A 🔔 bell in the Feed (and a badge on the Feed tab) shows likes and comments on your songs and friend requests. Accept or decline requests right there; tap a like or comment to jump to the song. Optional device alerts while SurSangam is open.
- **Cleaner audio.**
  - Safety limiter on the speaker/headphone output: no more digital clipping at high music volume or in karaoke mode.
  - Recording mix rebalanced (voice no longer drives the bus limiter), so the music stops pumping and dulling under your voice.
  - Karaoke centre-cancel level trimmed to stay under full scale.
  - Microphone picker. On Automatic, SurSangam avoids a Bluetooth headset's own mic (which drops the headset to phone-call quality) and detects headphones so echo cancellation (and the OS "call mode" processing) stays off.
  - Posted videos keep 192 kbps audio (was 128 kbps).
