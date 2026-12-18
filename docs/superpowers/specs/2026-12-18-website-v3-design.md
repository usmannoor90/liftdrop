# TouchSnap website v3: live demos, Retina video, no GIFs

Date: 2026-12-18 · Status: proposed

## Why

The site should make a Mac user feel the difference in five seconds and download.
Today it is one fast static page with soft 960–1280 px, 30 fps videos and two 500 KB GIFs.
The reference, macbartender.com, uses **no GIFs**: every moving picture is a live animation
drawn by the page itself, inside a dark grid of cards ("bento"), one feature per card.
That is why it is razor sharp on every screen and still loads fast. We do the same.

## Visitor and the one action

- **Visitor:** a Mac trackpad user (often from Windows) who finds tap-to-click laggy or
  wants a better Finder. Arrives from the GitHub README, Homebrew, search, or a post.
- **Action:** Download TouchSnap (zip), with the Homebrew command as the second way.

## Approaches (picked: A)

- **A. Live demos, no React (picked).** Keep one static `index.html` on GitHub Pages,
  no build step. Bento grid; each feature card has a live demo drawn in HTML/CSS/JS;
  re-recorded Retina 60 fps video for the real-app proof; the best React Bits *ideas*
  written as small vanilla pieces. Fastest page, matches what TouchSnap is about.
- **B. Move to React + React Bits.** Most ready-made effects, but a build step and a much
  heavier page (React, GSAP/three.js for the 3D ones). Works against "instant".
- **C. Static page + a few bundled React islands.** A build step for a handful of effects.

The user asked for "the best"; A is picked as the best fit. React Bits code is not copied
(licence not checked, and it is React); effects are written from scratch.

## Goals

- Every feature shown moving, sharp on Retina, without the visitor doing anything.
- First screen loads in under 1 s on a normal connection; whole page usable without video.
- Looks native to macOS 26/27: system font, glass, soft depth, the brand colors.

## Non-goals

- No React, no bundler, no web fonts, no 3D/WebGL backgrounds, no tracking.
- No invented proof: no fake testimonials, logos, star counts or download counts
  (GitHub has 1 star, 109 downloads: too small to show).
- README changes are a separate step (README keeps its GIFs; GitHub can't autoplay video).

## Anti-goals (fails even if it "works")

- Effects that make the page feel slow, janky on scroll, or hot on a laptop.
- Motion that ignores Reduce Motion or traps keyboard/VoiceOver users.
- Anything that looks like a template: emoji feature icons, gradient blobs, stock art.

## The page, top to bottom

1. **Nav (glass, sticky):** logo · Trackpad · Finder · FAQ · GitHub · **Download**.
2. **Hero.** H1 "Your trackpad, without the wait." (shiny sweep on "without the wait").
   Line: "Taps click the instant you lift. Drags drop the moment you let go. Free for Mac."
   Buttons: **Download for Mac** · copyable `brew install --cask usmannoor90/tap/touchsnap`.
   Visual: **live side-by-side race**: two drawn trackpads, "macOS" and "TouchSnap"; a finger
   taps both; TouchSnap's click flashes on lift, macOS's after its wait. Loops.
3. **Facts strip (real, measured, count up once):** Free & open source · 7 MB app ·
   0.2% CPU when idle · 18 MB memory · Apple silicon & Intel · macOS 13+.
4. **Trackpad bento** (kicker "Trackpad", H2 "Every tap waits. Every drag lingers."):
   - **Tap** (large card): finger dot taps, ripple, "click" fires on lift.
   - **Drag:** tap, tap-and-hold, drag a file icon, drops the moment the finger lifts.
   - **Two-finger right-click:** two dots, a context menu pops.
   - **Works in drawing and screenshot tools:** a selection rectangle drawn by tap-tap-drag.
   - **Palm guard:** a palm rests while typing, no click (keys light up, nothing fires).
5. **Finder bento** (kicker "Finder", H2 "A better right-click in Finder"):
   - **Cut & Paste** (large): ⌘X turns three files grey, the pill drops from the notch with a
     card each, ⌘V in another folder moves them, pill says "3 moved".
   - **Right-click menu:** menu opens, New File ▸ Markdown, `untitled.md` appears.
   - **Keys:** Return opens a folder, Delete goes back, like Windows Explorer.
   - **Upload and save windows:** the same menu inside an Open panel.
   - **Build your menu:** items toggling on/off in a mini settings list.
6. **"See it in the real app"**: 3 re-recorded clips in a drawn MacBook frame, tabs to
   switch (Taps · Cut & Paste · Right-click), play only while visible.
7. **The TouchSnap window:** fresh 2× screenshots of General, Tapping, Cut & Paste,
   Right-Click Menu in a tilted, draggable row.
8. **Up and running in a minute:** 3 steps (Download · Open · Follow the setup steps).
9. **FAQ:** keep today's questions.
10. **Final call:** "Stop waiting on your trackpad." Download + Patreon coffee line.

## Effects (vanilla, each small, all off under Reduce Motion)

- Shiny text sweep on the hero phrase (CSS only).
- Cursor spotlight + glowing border on bento cards (CSS variables set by one pointer listener).
- Reveal on scroll: fade + slight blur-in (IntersectionObserver, once).
- Count-up for the facts strip (once, when visible).
- Live demos: CSS keyframes, driven by a tiny timeline per card; paused when off screen
  (IntersectionObserver) and when the tab is hidden.
- Glass nav (backdrop-filter), magnetic hover on the Download button (desktop only).

## Media

- **Re-record** 3 clips at Retina 2× (1:1 pixels), 60 fps, clean desktop, real cursor:
  Try It board taps + tap-tap-drag; Cut & Paste with the pill; right-click New File.
  User does the taps; I set up each shot, crop and encode.
- **Encode:** H.264 MP4 (Safari/all) + AV1 WebM (Chrome/Firefox, smaller), ~8–12 s loops,
  `preload="none"`, AVIF/WebP posters, sizes listed per file.
- **Screenshots:** re-capture the settings pages at 2×, serve WebP/AVIF with PNG fallback.
- **Remove from the site:** `tapwise-demo.gif`, `cut-paste.gif`, `right-click.gif` (README
  still uses them until its own update).

## Constraints

- One `docs/index.html` (inline CSS/JS, as today); GitHub Pages; no build step.
- Colors: Dark Emerald `#02110c`, Olive `#1a422f`, Cream Beige `#f3ebd6`; system font.
- Budget: HTML+CSS+JS ≤ 90 KB gzipped-equivalent target; first screen ≤ 300 KB with no video;
  Lighthouse Performance and Accessibility ≥ 95 on mobile.
- Accessibility: every demo has a text description (`aria-label`/caption), keyboard order
  matches visual order, Reduce Motion shows a still frame, contrast AA.
- Works in Safari, Chrome, Firefox; phone layout stacks cards in one column.
- Keep SEO/FAQ structured data and the social preview image (refresh the image).

## Left to the builder

Exact timing of each demo, card sizes in the grid, which screenshot leads the row,
the shade steps between the three brand colors.

## Done when

All sections above are live on usmannoor90.github.io/touchsnap, every demo loops and
pauses correctly, Reduce Motion is respected, the budget and Lighthouse targets are met
on desktop and phone, and the GIFs are gone from the site.
