---
layout: home
title: ScaleBar
titleTemplate: Sharp external monitors on a Mac

hero:
  name: ScaleBar
  text: Make your external monitor look sharp.
  tagline: Pick how big things look on a Mac, with crisp HiDPI text at the sizes macOS doesn't offer. Brightness and volume too, all from the menu bar.
  image: { src: /logo.svg, alt: ScaleBar icon }
  actions:
    - { theme: brand, text: Install, link: '#install' }
    - { theme: alt, text: Source code, link: https://github.com/javedh-dev/ScaleBar }
    - { theme: alt, text: Sponsor, link: https://github.com/sponsors/javedh-dev }
---

<img class="shot light-only" src="/menu-light.png" width="430" alt="ScaleBar menu with a scale slider, brightness and volume sliders, and Pause scaling for video">
<img class="shot dark-only" src="/menu-dark.png" width="430" alt="ScaleBar menu with a scale slider, brightness and volume sliders, and Pause scaling for video">

## How to use it

1. Click the ScaleBar icon in the menu bar.
2. Drag the scale slider under your monitor's name. It shows the resolution each position gives.
3. Click the checkmark to apply it.

ScaleBar remembers the scale for each monitor. Brightness and volume sliders sit below it.

If a streaming service shows a black picture, choose **Pause scaling for video**, then **Resume scaling** when you're done.

## Permissions

Scaling needs no permissions. The keyboard's brightness and volume keys need Accessibility, which you can skip if you only want the sliders.

ScaleBar collects no data. It only goes online to check for updates, and only if you turn that on. See the [privacy policy](/privacy).

## Install {#install}

You need macOS 14 or later. Brightness and volume also need an Apple silicon Mac.

```sh
brew install --cask javedh-dev/tap/scalebar
```

Or download the zip from the [latest release](https://github.com/javedh-dev/ScaleBar/releases/latest) and move ScaleBar to Applications. The app is not notarized by Apple, so the first time, right-click it and choose **Open**. [More on installing](/install).

## Which monitors work

Any external monitor can be scaled. Brightness and volume need DDC/CI turned on in the monitor's own menu, and some docks, adapters and HDMI ports block it. They work with one external monitor at a time. See [what works where](/compatibility).
