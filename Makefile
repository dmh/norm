APP := build/Norm.app
DEV := build/Norm Dev.app
ID := $(shell plutil -extract CFBundleIdentifier raw Info.plist)
SRC := $(wildcard Sources/*/*.swift)
RES := Resources/AppIcon.icns install.sh
# By itself, `swift build` writes the oldest macOS as the SDK version into the program. For such a program, macOS
# draws the old look of menus and buttons.
BUILD = swift build --product Norm -Xlinker -platform_version -Xlinker macos \
	-Xlinker $(shell plutil -extract LSMinimumSystemVersion raw Info.plist) \
	-Xlinker $(shell xcrun --show-sdk-version)
# Without Xcode, `swift test` doesn't find the Swift Testing macros by itself.
TESTING := /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing

# Every release needs the same certificate: the versions before refuse an update with another one. It is shared
# by several apps and made outside this project. `CERT=-` builds without it.
CERT := dmh apps

# Turns off make's own rules: with them, `make install` would make a file `install` out of install.sh.
.SUFFIXES:

.PHONY: build unsigned check-certificate dev dist preview sheets icon sample test log clean

build: check-certificate unsigned
	codesign --force --options runtime --sign "$(CERT)" $(APP) || { \
		echo 'Error: not signed. When macOS asks if codesign may use the key, click "Always Allow".'; \
		exit 1; }

unsigned: build/Norm
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp Info.plist $(APP)/Contents/
	cp $(RES) $(APP)/Contents/Resources/
	cp build/Norm $(APP)/Contents/MacOS/

check-certificate:
	@[ "$(CERT)" = "-" ] || security find-identity -p codesigning | grep -qF '"$(CERT)"' || { \
		echo 'Error: the certificate "$(CERT)" with its private key is not in your keychain.'; \
		echo 'Import it. Without it, you can only build Norm Dev: make dev'; \
		exit 1; }

# `strip` takes out the debug data: it has the names of local folders, and `dist` makes this program public.
build/Norm: $(SRC) Package.swift
	$(BUILD) -c release
	mkdir -p build
	strip -S -o $@ "$$(swift build -c release --show-bin-path)/Norm"

# The same program as a second app: with its own ID, it has its own settings. It needs no certificate.
# `open -n`: for a moment macOS still takes the old one for running, and then a plain `open` often fails.
dev: unsigned build/dev.icns
	mv $(APP)/Contents/MacOS/Norm "$(APP)/Contents/MacOS/Norm Dev"
	cp build/dev.icns $(APP)/Contents/Resources/AppIcon.icns
	plutil -replace CFBundleExecutable -string "Norm Dev" $(APP)/Contents/Info.plist
	plutil -replace CFBundleName -string "Norm Dev" $(APP)/Contents/Info.plist
	plutil -replace CFBundleIdentifier -string $(ID).dev $(APP)/Contents/Info.plist
	codesign --force --options runtime --sign - $(APP)
	pkill -x "Norm Dev" || true
	rm -rf "$(DEV)"
	mv $(APP) "$(DEV)"
	open -n "$(DEV)"

# The app icon in orange.
build/dev.icns: Resources/AppIcon.svg
	mkdir -p build
	sed -e 's/#E9EDF0/#FFB457/' -e 's/#CBD3D9/#E2601B/' $< > build/dev.svg
	sips -s format icns -Z 512 build/dev.svg --out $@

# The download of a release. Without a version in its name, `releases/latest/download/Norm.zip` is always the
# newest one. Without `--norsrc`, `unzip` puts `._` files in the app, and they break its signature.
dist: build
	mkdir -p dist
	ditto -c -k --norsrc --keepParent $(APP) dist/Norm.zip
	sh install.sh --check dist/Norm.zip || { \
		echo 'Error: nobody could install this zip. install.sh wants the certificate in its `signature` line.'; \
		exit 1; }

# The README pictures, with the default blue accent color and English numbers. Don't click or type while it runs: it
# opens the menus for half a minute.
preview:
	sips -s format png -Z 256 Resources/AppIcon.svg --out docs/icon.png
	$(BUILD)
	"$$(swift build --show-bin-path)/Norm" --preview docs -AppleAccentColor 4 -AppleLocale en_US

# The icons and menus in all their states next to each other, to judge a change in the drawing.
sheets:
	mkdir -p .tmp/viz
	$(BUILD)
	"$$(swift build --show-bin-path)/Norm" --sheets .tmp/viz

# After a change to AppIcon.svg.
icon:
	mkdir -p build/AppIcon.iconset
	for size in 16 32 128 256 512; do \
		sips -s format png -Z $$size Resources/AppIcon.svg \
			--out build/AppIcon.iconset/icon_$${size}x$${size}.png; \
		sips -s format png -Z $$((size * 2)) Resources/AppIcon.svg \
			--out build/AppIcon.iconset/icon_$${size}x$${size}@2x.png; \
	done
	iconutil --convert icns --output Resources/AppIcon.icns build/AppIcon.iconset

# Three readings, one a second, to compare with `top` and Activity Monitor.
sample:
	$(BUILD)
	"$$(swift build --show-bin-path)/Norm" --sample

test:
	swift test -Xswiftc -plugin-path -Xswiftc $(TESTING)

log:
	/usr/bin/log show --last 15m --info --style compact --predicate 'subsystem BEGINSWITH "$(ID)"'

clean:
	rm -rf build .build dist
