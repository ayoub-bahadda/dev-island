# Contributing

Thanks for helping. Keep changes small and focused, with one topic per pull request.

## Setup

Install Blood at the version pinned in `package.blood` (see the README), then run:

```sh
make check lint test
```

All three must pass before you open a pull request. CI runs the same targets and builds the app.

## Ground rules

- **Pure model, effects at the edge.** `src/model.blood`, `src/agents.blood` and `src/forms.blood` never do I/O. If `update` needs
  something done (open a URL, kill a pid, run a probe), it records the request in `Island.fx`
  and `main.blood` carries it out.
- **Never block the UI.** Anything slower than a few milliseconds runs through `spawn_bg`, and
  its result is picked up on a later tick.
- **Cheap when closed.** Measure CPU after changes, for example
  `top -l 1 -pid $(pgrep -f dev-island) -stats time` 30 seconds apart. Avoid continuously
  animated styles (`animate: true` on something that changes every tick, or canvas drifts).
- **Tests for behaviour.** Parsers, geometry and `update` rules get a test in
  `src/model_tests.blood`, agent and form behaviour in `src/agents_tests.blood`. Do not test wiring or drawing.
- **Changelog.** Add a line under `## [Unreleased]` in `CHANGELOG.md` for any user-visible change.

## Commits

Use [Conventional Commits](https://www.conventionalcommits.org): `feat:`, `fix:`, `perf:`,
`docs:`, `refactor:`, `test:`, `ci:`, `chore:`.

## Releasing

1. Bump `version` in `package.blood`, and move the `Unreleased` notes in `CHANGELOG.md` under
   the new version.
2. Commit, then run `git tag vX.Y.Z && git push --tags`.
3. The release workflow checks that the tag matches the version, runs the tests, and publishes
   the zipped app with checksums.
