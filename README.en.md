[Русский](README.md) | **English**

<p align="center">
  <img src="art/readme-icon.png" width="220" alt="chistonet">
</p>

<h1 align="center">chistonet</h1>

<p align="center">
  <strong>The web without unnecessary visual noise.</strong><br>
  A minimalist browser for older iPhones and iPads, based on <a href="https://github.com/sqmrak/yozora">Yozora</a>.
</p>

<!-- chisto-gallery:start -->
## Screenshots

<table align="center">
  <tr>
    <td align="center" width="50%">
      <a href="art/screenshots/IMG_0049.PNG"><img src="art/screenshots/IMG_0049.PNG" width="260" alt="Browsing"></a><br>
      <strong>Browsing</strong>
    </td>
    <td align="center" width="50%">
      <a href="art/screenshots/IMG_0050.PNG"><img src="art/screenshots/IMG_0050.PNG" width="260" alt="Page settings"></a><br>
      <strong>Page settings</strong>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <a href="art/screenshots/IMG_0051.PNG"><img src="art/screenshots/IMG_0051.PNG" width="260" alt="General settings"></a><br>
      <strong>General settings</strong>
    </td>
    <td align="center" width="50%">
      <a href="art/screenshots/IMG_0052.PNG"><img src="art/screenshots/IMG_0052.PNG" width="260" alt="Browser menu"></a><br>
      <strong>Browser menu</strong>
    </td>
  </tr>
</table>
<!-- chisto-gallery:end -->

## Install

Add this repository in **Cydia** → **Sources** → **Edit** → **Add**:

```text
https://checklist2012.github.io/cydia/
```
[Releases](https://github.com/checklist2012/chistonet/releases) has .ipa 

## About

**chistonet** is a customized version of Yozora with a WebKit-based browser engine and native UIKit interface, designed for comfortable reading and navigation on older devices.

- Global black OLED styling for web pages, including sites without a native dark theme.
- Optional image-loading blocker.
- Empty black start page.
- Larger navigation buttons and address field, simplified interface.
- Custom search engine URL templates with `%s` query substitution.
- Tabs, history, bookmarks, and essential browser settings.
- Yozora's ad-blocking and private-browsing mechanisms retained.

### Differences from Yozora

Removed the password manager and password autofill, built-in page translation and translation prompts, automatic updater, About screen, alternative decorative themes and appearance editors, mascots, custom animations, and some obsolete graphical assets. The interface and auxiliary code have been simplified while retaining the browser engine and its essential functionality.

## Installation

| Architecture | Minimum iOS | Formats |
|---|---|---|
| armv7 | 5.0 | DEB, IPA |
| arm64 | 9.0 | DEB, IPA |

DEB installation requires a jailbroken device. IPA installation requires a compatible signing and installation method.

Prebuilt packages will be available in [Releases](https://github.com/checklist2012/chistonet/releases) when published. Until then, build them from source.

## Building

Use [meow](https://github.com/sqmrak/meow), compatible SDKs and a linker supporting armv7. Configure `YOZORA_SDK_V7`, `YOZORA_SDK_V64`, `YOZORA_SDK_V64_VERSION`, `YOZORA_CRT_V7` and `YOZORA_LD`:

```sh
meow build ipa-armv7 ipa-arm64 deb-armv7 deb-arm64
```

Packages are placed in `build/ipa/`. Internal Yozora build target and file names are retained for compatibility.

## Known limitations

Modern websites may not work completely. HTML5 video, including MP4, HLS and YouTube playback, is not guaranteed on older iOS versions. Global OLED styling may affect individual pages.

## License
- Based on [Yozora](https://github.com/sqmrak/yozora) by [sqmrak](https://github.com/sqmrak).
- Built with [meow](https://github.com/sqmrak/meow).
- Source code: GNU GPL v3, as specified by the original license file. Dependency notices and licenses are retained.
- Icon illustration supplied by the project owner; rights in the original illustration remain with its rights holder.
