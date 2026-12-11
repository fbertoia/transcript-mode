PREFIX ?= $(HOME)/.local
APP_DIR ?= $(HOME)/Applications
APP = build/Transcript Mode.app
BUNDLE_ID = io.github.fbertoia.TranscriptMode
ARCHS = --arch arm64 --arch x86_64

.PHONY: build app install uninstall clean

build:
	swift build -c release $(ARCHS)

app: build build/AppIcon.icns
	rm -rf "$(APP)"
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp "$$(swift build -c release $(ARCHS) --show-bin-path)/TranscriptModeApp" "$(APP)/Contents/MacOS/TranscriptMode"
	cp build/AppIcon.icns "$(APP)/Contents/Resources/"
	sed "s/__BUNDLE_ID__/$(BUNDLE_ID)/" Scripts/Info.plist > "$(APP)/Contents/Info.plist"
	codesign --force --sign - "$(APP)"

build/AppIcon.icns: Scripts/make-icon.swift Scripts/make-icon.sh
	Scripts/make-icon.sh build/AppIcon.icns

install: app
	mkdir -p "$(PREFIX)/bin" "$(APP_DIR)"
	cp "$$(swift build -c release $(ARCHS) --show-bin-path)/transcript-mode" "$(PREFIX)/bin/"
	rm -rf "$(APP_DIR)/Transcript Mode.app"
	cp -R "$(APP)" "$(APP_DIR)/"
	@echo "Installed $(PREFIX)/bin/transcript-mode and $(APP_DIR)/Transcript Mode.app"

uninstall:
	-pkill -x TranscriptMode
	rm -f "$(PREFIX)/bin/transcript-mode"
	rm -rf "$(APP_DIR)/Transcript Mode.app"

clean:
	rm -rf .build build
