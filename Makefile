# Dev Island — build, test and install the macOS app.
# Requires the Blood toolchain (see README) and Xcode Command Line Tools.

BLOOD      ?= blood
VERSION    := $(shell sed -n 's/^ *version: "\(.*\)"/\1/p' package.blood)
BUILD      := build
APP        := $(BUILD)/Dev Island.app
BIN        := $(APP)/Contents/MacOS/dev-island
PREFIX     ?= $(HOME)/Applications

.PHONY: all check lint test build app install uninstall run screenshots film dist clean

all: check test app

check:
	$(BLOOD) check

lint:
	$(BLOOD) lint

test:
	$(BLOOD) test

build:
	@mkdir -p $(BUILD)
	$(BLOOD) build dev_island.main -o $(BUILD)/dev-island

app: build
	@mkdir -p "$(APP)/Contents/MacOS"
	cp $(BUILD)/dev-island "$(BIN)"
	sed 's/__VERSION__/$(VERSION)/' packaging/Info.plist > "$(APP)/Contents/Info.plist"
	@# Binds Info.plist to the binary, so macOS remembers permissions under the app's identifier.
	codesign --force --sign - "$(APP)"
	@echo "built $(APP) ($(VERSION))"

install: app
	@mkdir -p "$(PREFIX)"
	rm -rf "$(PREFIX)/Dev Island.app"
	cp -R "$(APP)" "$(PREFIX)/"
	@echo "installed to $(PREFIX)/Dev Island.app"

uninstall:
	rm -rf "$(PREFIX)/Dev Island.app"

run: build
	$(BUILD)/dev-island

# Regenerates the README images from a fixed demo state (no real pids or tracks).
screenshots: build
	$(BUILD)/dev-island --docs docs

# Renders the release film (1080p60) with the app itself.
film: build
	film/make.sh

dist: app
	cd $(BUILD) && ditto -c -k --norsrc --noextattr --keepParent "Dev Island.app" "dev-island-$(VERSION)-macos-arm64.zip"
	@echo "$(BUILD)/dev-island-$(VERSION)-macos-arm64.zip"

clean:
	rm -rf $(BUILD)
