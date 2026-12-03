CONFIG ?= Debug
# Builds for this Mac only. scripts/release.sh overrides it to build for both architectures.
DESTINATION ?= platform=macOS,arch=$(shell uname -m)
# Debug builds are "Picky Dev", see project.yml.
APP_NAME := $(if $(filter Debug,$(CONFIG)),Picky Dev,Picky)
APP := build/Build/Products/$(CONFIG)/$(APP_NAME).app
XCODEBUILD := xcodebuild -project Picky.xcodeproj -scheme Picky -derivedDataPath build \
	-destination "$(DESTINATION)" -quiet

.PHONY: project build run install release publish test clean quit

project:
	xcodegen generate --quiet

build: project
	$(XCODEBUILD) -configuration $(CONFIG) build

# Quit the running build (Picky Dev in Debug, Picky in Release) and wait until it has exited.
quit:
	@pkill -x "$(APP_NAME)" || true
	@while pgrep -x "$(APP_NAME)" >/dev/null; do sleep 0.2; done

run: build quit
	open "$(APP)"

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
