XCODEBUILD = xcodebuild -project AutoSwitch.xcodeproj -scheme AutoSwitch -derivedDataPath .build/DerivedData
APP = build/AutoSwitch.app

.PHONY: build run test

build:
	$(XCODEBUILD) -configuration Release -destination 'generic/platform=macOS' \
		CONFIGURATION_BUILD_DIR="$(CURDIR)/build" -quiet build
	codesign --verify --strict --deep "$(APP)"
	@echo "Built $(APP)"

run: build
	open "$(APP)"

test:
	$(XCODEBUILD) -configuration Debug -destination 'platform=macOS,arch=$(shell uname -m)' test
