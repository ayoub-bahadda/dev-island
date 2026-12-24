<p align="center">
  <img src="docs/banner.png" alt="dev island: a dynamic island for developers, written in Blood" width="100%">
</p>

<p align="center">
  <a href="../../actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/ayoub-bahadda/dev-island/ci.yml?branch=main&style=flat-square&label=ci&color=e11d48&labelColor=0b0b0c"></a>
  <a href="../../releases"><img alt="Release" src="https://img.shields.io/github/v/release/ayoub-bahadda/dev-island?style=flat-square&color=e11d48&labelColor=0b0b0c"></a>
  <img alt="macOS 15+ · Apple Silicon" src="https://img.shields.io/badge/macOS-15%2B%20·%20Apple%20Silicon-e11d48?style=flat-square&labelColor=0b0b0c">
  <a href="https://github.com/anomalyco/blood"><img alt="Written in Blood" src="https://img.shields.io/badge/written%20in-blood-e11d48?style=flat-square&labelColor=0b0b0c"></a>
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-e11d48?style=flat-square&labelColor=0b0b0c"></a>
</p>

<p align="center">
  <b>The notch, put to work.</b> Open ports, music, machine load and your cloud context,<br>
  one hover away and drawn on the GPU in pure <a href="https://github.com/anomalyco/blood">Blood</a>.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#use">Use</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#develop">Develop</a> ·
  <a href="CHANGELOG.md">Changelog</a>
</p>

---

## At a glance

<table>
<tr>
<td width="55%" valign="top">
<img src="docs/island-open.png" alt="Dev Island open" width="100%">
</td>
<td valign="top">

**🩸 Live blood**<br>
Dithered metaballs in the [blood-lang.org](https://blood-lang.org) style, animated only while open.

**🔌 Open ports**<br>
Every listening TCP port with its process, pid and address, your own servers first. Click a
row to open `localhost:PORT`; press ✕ twice to stop the process.

**🎧 Spotify**<br>
Track, progress, previous / play-pause / next.

**📈 Machine load**<br>
CPU and memory straight from Mach counters.

**☁️ Azure context**<br>
The active `az` subscription, so `terraform apply` hits the one you meant.

</td>
</tr>
</table>

Closed, it hugs the notch and keeps the essentials in view, using about 0.2% CPU:

<p align="center">
  <img src="docs/island-closed.png" alt="Dev Island closed around the notch" width="341">
</p>

## Install

> Requires macOS 15+ on Apple Silicon.

**Download.** Grab `dev-island-<version>-macos-arm64.zip` from [Releases](../../releases), unzip
it and drag **Dev Island.app** into `~/Applications`. The build is not notarized, so clear the
quarantine flag once:

```sh
xattr -dr com.apple.quarantine ~/Applications/Dev\ Island.app
```

**Build from source.** You need Xcode Command Line Tools and the Blood toolchain:

```sh
curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/v0.0.21/tools/install/install.sh
sh install.sh && export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/ayoub-bahadda/dev-island && cd dev-island
make install
```

To have it start with your Mac, add it under **System Settings → General → Login Items**.

## Use

| | |
|---|---|
| **Peek** | hover the island |
| **Keep open / close** | click the strip, or <kbd>⌥</kbd> <kbd>Space</kbd> from anywhere |
| **Open a port** | click its row |
| **Stop a process** | ✕ then **kill?** |
| **Quit** | ⏻ bottom right |

The first time it reads Spotify, macOS asks whether Dev Island may control Spotify. If you
decline, the music row stays hidden. Nothing else needs a permission.

## How it works

```mermaid
flowchart LR
    subgraph loop["run loop · main.blood"]
        U["update<br><i>pure</i>"] -- "Island.fx" --> E["effects"]
    end
    E -- "every tick" --> N["native/<br>Mach CPU · memory"]
    E -- "background" --> P["lsof · osascript<br>→ $TMPDIR files"]
    P -. "next tick" .-> E
    E --> W["place_mac.m<br>notch-centred panel"]
    U --> V["view.blood<br>ui · GPU"]
    T["texture.blood<br>metaballs + dither"] --> V
```

- **Pure core.** `update` never does I/O. It records requests in `Island.fx` (open a URL, kill
  a pid, ask Spotify), and the loop carries them out. That keeps the behaviour testable without
  a window.
- **Never blocks.** `lsof` and AppleScript run in the background and write to temp files that
  the next tick reads. A slow Spotify reply can't freeze the island.
- **Notch-exact.** The panel is placed natively and centred on the camera housing (which isn't
  always centred on the screen). Without a notch, it centres on the menu bar.
- **Cheap at rest.** No continuous animations while closed. Probes slow down when you're not
  looking.

## Develop

```sh
make check        # types, ownership and effects
make lint
make test         # parsers, geometry, update rules, texture
make run          # build and run from the terminal
make screenshots  # re-render docs/ from a fixed demo state
make dist         # zipped .app in build/
```

```text
dev-island/
├── src/
│   ├── model.blood        state, parsers, geometry, update (pure)
│   ├── view.blood         everything that is drawn
│   ├── texture.blood      blood metaballs, shading, ordered dither
│   ├── sys.blood          native counters, background probes, placement
│   ├── main.blood         run loop and effects
│   ├── docs.blood         renders the README images from demo data
│   └── model_tests.blood
├── native/                Mach counters · AppKit panel placement
├── packaging/Info.plist   app bundle metadata
└── docs/                  images used here
```

The README images are rendered by the app's own `draw` from a demo state (`make screenshots`),
so they never contain your real pids, tracks or subscriptions.

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## Status

Blood is pre-alpha, with no compatibility promises before 1.0, and so is this app. The
toolchain is pinned in `package.blood`.

## License

[MIT](LICENSE) © Ayoub Bahadda
