# Changelog

All notable changes are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.6.0] - 2026-12-26

### Added
- See which files an answer changed: click **files changed** under it. Click a file to open it.
- Blue, besides red: click **color** on the SYSTEM page. The choice is remembered.

### Fixed
- A very large message from omp no longer ends its agent.
- Building from source works again with a fresh Blood install, which refused the old 0.0.21 pin. The app
  is now built with Blood 0.0.23.

## [0.5.0] - 2026-12-24

### Added
- Conversations and settings survive quitting, crashes and restarts. Follow up on any of the last 30.
- News from an agent slides out below the closed notch: the start of its answer, or its question.
- Answer approvals and menus with the number keys.
- Page back through a conversation, copy an answer, or go on with it in a terminal.
- Start at login, on the SYSTEM page.
- Guidance on the first page when omp is missing or no subscription is connected.

### Changed
- One clean drop for every sound, instead of the choir.
- Starting a task opens it, so quick answers appear where you are looking.
- New agents start in your home folder until you pick another. The choice is remembered.
- ⌥⇧Space with the island closed always starts a new task.
- Finished agents give up their process after two minutes and resume when needed.
- Quitting while agents work asks first. Ports are only looked up on their page.
- With "Reduce motion" on in macOS, the background stays still.

### Fixed
- An answer given in several parts showed only its last part.
- The island stayed in the wrong place when a display was connected or closed.
- Agents left running by a crash are ended at the next start.
- A long task title no longer wraps next to the page arrows.
- Text no longer re-wraps for a moment while the panel opens.

## [0.4.0] - 2026-12-24

### Added
- Voice: dictate a task or a reply with the microphone button or ⌥⇧Space.
- Ray-marched 3D blood behind the panel. It leans toward the pointer and speeds up while agents work.
- Agents' replies are shown as markdown: headings, lists, code, tables, quotes and links.
- Sounds when an agent finishes, asks or fails. Turn them off on the SYSTEM page.

### Changed
- The panel opens while the pointer is over it and closes when it leaves. No click needed.
- The panel is narrower, and only as tall as its page needs.

### Fixed
- Volume and seek bars can be dragged, and no longer jump back after a change.
- Quitting the island no longer leaves omp processes behind.

## [0.3.0] - 2026-12-24

### Added
- Coding agents: type a task, choose a folder and model, and an omp agent runs it in the
  background. Follow its progress, read the reply, follow up, steer it mid-run or stop it.
- Approvals and questions from agents are answered in the island. The closed notch shows how
  many agents are working and blinks when one needs you.
- Accounts page to sign in with Claude, ChatGPT, Copilot, Gemini, Cursor and other subscriptions.
- Spotify page with halftone cover art, seeking, volume, shuffle and repeat.

### Changed
- New look after blood-lang.org: black and one red, square corners, stamps, stippled bars.
- Ports, machine load and the Azure subscription moved to the SYSTEM page. Quit is there too.

## [0.2.0] - 2026-12-24

### Added
- Island wrapped around the notch, opened by hover, a click, or ⌥Space.
- Open TCP ports with process, pid and address. Click to open in the browser, ✕ twice to
  stop the process. Your own servers are listed before desktop apps.
- Spotify now playing, with previous / play-pause / next.
- CPU and memory from Mach counters, a clock, and the active Azure subscription.
- Live dithered blood metaball texture in the blood-lang.org style.
- No Dock icon or ⌘Tab entry.
