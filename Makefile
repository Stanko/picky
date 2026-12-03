CONFIG ?= Debug
# Builds for this Mac only. scripts/release.sh overrides it to build for both architectures.
DESTINATION ?= platform=macOS,arch=$(shell uname -m)
APP := build/Build/Products/$(CONFIG)/Picky.app
XCODEBUILD := xcodebuild -project Picky.xcodeproj -scheme Picky -derivedDataPath build \
	-destination "$(DESTINATION)" -quiet

.PHONY: project build run install release publish test clean quit

project:
	xcodegen generate --quiet

build: project
	$(XCODEBUILD) -configuration $(CONFIG) build

# Quit a running Picky and wait until it has exited.
quit:
	@pkill -x Picky || true
	@while pgrep -x Picky >/dev/null; do sleep 0.2; done

run: build quit
	open $(APP)

test: project
	$(XCODEBUILD) test

install:
	scripts/install.sh

release:
	scripts/release.sh

publish:
	scripts/publish.sh

clean:
	rm -rf build Picky.xcodeproj
