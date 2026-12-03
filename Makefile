APP := build/Build/Products/Debug/Picky.app

.PHONY: project build run install test clean

project:
	xcodegen generate --quiet

build: project
	xcodebuild -project Picky.xcodeproj -scheme Picky -configuration Debug \
		-derivedDataPath build -destination "platform=macOS,arch=$(shell uname -m)" -quiet build

run: build
	-pkill -x Picky && sleep 1
	open $(APP)

test: project
	xcodebuild -project Picky.xcodeproj -scheme Picky -derivedDataPath build \
		-destination "platform=macOS,arch=$(shell uname -m)" -quiet test


install:
	scripts/install.sh

clean:
	rm -rf build Picky.xcodeproj
