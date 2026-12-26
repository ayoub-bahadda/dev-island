<p align="center">
  <img src="docs/banner.png" alt="dev island: your coding agents, in the notch, written in Blood" width="100%">
</p>

<p align="center">
  <a href="../../actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/ayoub-bahadda/dev-island/ci.yml?branch=main&style=flat-square&label=ci&color=e11d48&labelColor=0b0b0c"></a>
  <a href="../../releases"><img alt="Release" src="https://img.shields.io/github/v/release/ayoub-bahadda/dev-island?style=flat-square&color=e11d48&labelColor=0b0b0c"></a>
  <img alt="macOS 15+ · Apple Silicon" src="https://img.shields.io/badge/macOS-15%2B%20·%20Apple%20Silicon-e11d48?style=flat-square&labelColor=0b0b0c">
  <a href="https://github.com/anomalyco/blood"><img alt="Written in Blood" src="https://img.shields.io/badge/written%20in-blood-e11d48?style=flat-square&labelColor=0b0b0c"></a>
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-e11d48?style=flat-square&labelColor=0b0b0c"></a>
</p>

<p align="center">
  <b>The notch, put to work.</b> Start coding agents on the subscriptions you already pay for,<br>
  answer and steer them from the notch. Drawn on the GPU in pure <a href="https://github.com/anomalyco/blood">Blood</a>.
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
<td width="50%"><img src="docs/island-agents.png" alt="Three agents: one asking, one working, one done"></td>
<td width="50%"><img src="docs/island-ask.png" alt="An agent asking to run a command"></td>
</tr>
<tr>
<td valign="top"><b>Agents.</b> Type a task, pick a folder and a model, press Enter. Each task is its own <a href="https://omp.sh">omp</a> agent running in the background.</td>
<td valign="top"><b>Answers.</b> Approve commands and answer questions without leaving what you're doing. The closed notch blinks <code>ASKS</code> when one is waiting.</td>
</tr>
<tr>
<td><img src="docs/island-reply.png" alt="An agent's reply with a follow-up box"></td>
<td><img src="docs/island-accounts.png" alt="Subscriptions, connected and not"></td>
</tr>
<tr>
<td valign="top"><b>Steering.</b> Read the reply as proper markdown, follow up, redirect it mid-run, or stop it. Page back through earlier answers.</td>
<td valign="top"><b>Accounts.</b> Sign in to Claude, ChatGPT, Copilot, Gemini, Cursor and others in your browser. No API keys.</td>
</tr>
<tr>
<td><img src="docs/island-files.png" alt="The files an answer changed, with lines added and removed"></td>
<td><img src="docs/island-music.png" alt="Spotify with halftone cover art"></td>
</tr>
<tr>
<td valign="top"><b>Changes.</b> See which files an answer touched and by how much, and open them with a click.</td>
<td valign="top"><b>Spotify.</b> Covers printed in three inks. Drag the bars to seek and set the volume; shuffle, repeat, skip.</td>
</tr>
<tr>
<td><img src="docs/island-voice.png" alt="Dictating a task, with a live waveform"></td>
<td><img src="docs/island-empty.png" alt="The empty page over 3D blood"></td>
</tr>
<tr>
<td valign="top"><b>Voice.</b> Press the microphone or <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> and say it. Pause to check the text, or press again to start the agent.</td>
<td valign="top"><b>3D blood.</b> Ray-marched metaballs behind everything. They lean toward the pointer and churn faster while agents work.</td>
</tr>
<tr>
<td><img src="docs/island-system.png" alt="CPU, memory and open ports"></td>
</tr>
<tr>
<td valign="top"><b>System.</b> CPU, memory, the active Azure subscription, and every open port: click to open it, stop its process in two clicks.</td>
</tr>
</table>

When an agent finishes or needs you, one clean drop sounds and the news slides out under the notch
for a few seconds. Hover to read the rest:

<p align="center">
  <img src="docs/island-notice.png" alt="An answer shown below the closed notch" width="420">
</p>

Closed, it hugs the notch and shows how many agents are working:

<p align="center">
  <img src="docs/island-closed.png" alt="Dev Island closed around the notch" width="341">
</p>

## Install

> Requires macOS 15+ on Apple Silicon. Agents need [omp](https://omp.sh) installed; Spotify and
> the system page work without it.

**Download.** Grab `dev-island-<version>-macos-arm64.zip` from [Releases](../../releases), unzip
it and drag **Dev Island.app** into `~/Applications`. The build is not notarized, so clear the
quarantine flag once:

```sh
xattr -dr com.apple.quarantine ~/Applications/Dev\ Island.app
```

**Build from source.** You need Xcode Command Line Tools and the Blood toolchain:

```sh
curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/v0.0.23/tools/install/install.sh
sh install.sh && export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/ayoub-bahadda/dev-island && cd dev-island
make install
```

To have it start with your Mac, click **start at login** on the SYSTEM page.

## Use

| | |
|---|---|
| **Open** | hover the island; it closes when the pointer leaves |
| **Open / close by keyboard** | <kbd>⌥</kbd> <kbd>Space</kbd> from anywhere |
| **Dictate a task** | <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Space</kbd> or the microphone. Again to send, **edit** to stop, <kbd>Esc</kbd> to discard |
| **Change the spoken language** | click the two letters beside the microphone |
| **Sound, start at login** | bottom of SYSTEM |
| **Red or blue** | **color**, bottom of SYSTEM |
| **Start an agent** | type a task, <kbd>Enter</kbd> |
| **Go back / close** | <kbd>Esc</kbd> |
| **Steer or follow up** | open the agent, type, <kbd>Enter</kbd>. Works days later too |
| **Approve or answer** | click, or press the number |
| **See what it changed** | **files changed**, under the answer. Click a file to open it in your text editor |
| **Take it to a terminal** | **go on in terminal** opens the same conversation in omp |
| **Let agents run commands unasked** | click **commands ask first**; applies to agents you start afterwards |
| **Stop a port's process** | **stop**, then **KILL?** |
| **Quit** | bottom right of SYSTEM. Running agents stop with it; conversations are there when you come back |

The list covers what agents change with their editing tools, not what a shell command does to files.

With **ask first**, agents read and edit files on their own and ask before running commands. With
**run freely** they ask for nothing, so use it on work you can throw away.

**What it keeps.** Settings and your last 30 conversations, in
`~/Library/Application Support/Dev Island/state.json`, readable only by you. omp keeps the full sessions.

**Voice privacy.** Speech is transcribed on your Mac when macOS has the language's dictation model.
When it doesn't, Apple's servers transcribe it and the island says so while you speak. The
microphone is on only while the waveform shows.

macOS asks before Dev Island may use the microphone and speech recognition, before it may control Spotify, and again the first time an agent works in
a protected folder such as Desktop or Documents.

## How it works

```mermaid
flowchart LR
    U["update<br><i>pure</i>"] -- "Island.fx" --> E["main.blood<br>effects"]
    E -- "JSON lines" --> A["native/agent_mac.c<br>pipes"]
    A <--> O["omp --mode rpc-ui<br>one per agent"]
    O -- "events, questions" --> A
    A -- "agents.blood · forms.blood<br><i>pure</i>" --> U
    E -- "background" --> P["lsof · osascript · curl"]
    U --> V["view.blood<br>ui · GPU"]
```

- **Pure core.** `update` and the omp protocol never do I/O. They record requests in `Island.fx`,
  and the loop carries them out, so agent runs, approvals and forms are tested without a window.
- **Never blocks.** Agent pipes are non-blocking and wake the loop only when there is something to
  read. `lsof`, AppleScript and downloads run in the background.
- **Processes are a cache.** A finished agent gives its omp process back after two minutes. A
  follow-up resumes the session in about a second.
- **Survives a crash.** State is saved as it changes, and agents a crash left running are ended at
  the next start.
- **Forms, natively.** omp's `ask` questions are HTML forms. `forms.blood` parses them into
  fields the island shows one at a time. One it can't show is declined, never left hanging.
- **Made in Blood.** The 3D scene, the markdown layout and the sound are computed in Blood, with no
  assets. Only what macOS alone can do is native: windows, the microphone, speech recognition and
  child processes.
- **Notch-exact.** The panel is centred on the camera housing, which isn't always centred on the
  screen. Without a notch, it centres on the menu bar.

## Develop

```sh
make check        # types, ownership and effects
make lint
make test         # parsers, geometry, update rules, texture
make run          # build and run from the terminal
make screenshots  # re-render docs/ from a fixed demo state
make film         # render the release film (1080p60) with the app itself
make dist         # zipped .app in build/
```

```text
dev-island/
├── src/
│   ├── model.blood        state, parsers, geometry, update (pure)
│   ├── agents.blood       the omp protocol: lines in, lines out (pure)
│   ├── forms.blood        questions, HTML form parsing, answers (pure)
│   ├── view.blood         everything that is drawn
│   ├── markdown.blood     replies laid out as wrapped, inked lines (pure)
│   ├── scene.blood        the ray-marched 3D blood
│   ├── store.blood        what is remembered between launches (pure)
│   ├── sound.blood        the synthesised drop
│   ├── texture.blood      dither, halftone covers, stippled bars
│   ├── sys.blood          native calls and background probes
│   ├── main.blood         run loop and effects
│   ├── docs.blood         renders the README images from demo data
│   ├── desktop.blood      the recreated macOS desktop the film plays on
│   └── film.blood         the release film, with score.blood as its soundtrack
├── native/                agent pipes · speech · Mach counters · panel placement and focus
├── film/                  the voice, and the 3D MacBook that plays the film
├── packaging/Info.plist   app bundle metadata
└── docs/                  images used here
```

The README images are rendered by the app's own `draw` from a demo state (`make screenshots`),
so they never contain your real tasks, tracks or subscriptions.

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## Status

Blood is pre-alpha, with no compatibility promises before 1.0, and so is this app. The
toolchain is pinned in `package.blood`.

## License

[MIT](LICENSE) © Ayoub Bahadda
