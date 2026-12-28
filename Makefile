APP := build/Norm.app
BIN := $(APP)/Contents/MacOS/Norm
SRC := $(wildcard Sources/*.swift)

.PHONY: build run preview install clean

build: $(BIN)

$(BIN): $(SRC) Info.plist
	mkdir -p $(APP)/Contents/MacOS
	cp Info.plist $(APP)/Contents/Info.plist
	swiftc -O -swift-version 6 -target arm64-apple-macos14 $(SRC) -o $(BIN)
	codesign --force --sign - $(APP)

run: build
	pkill -x Norm || true
	open $(APP)

preview: build
	mkdir -p .tmp/viz
	$(BIN) --preview .tmp/viz

install: build
	pkill -x Norm || true
	rm -rf ~/Applications/Norm.app
	mkdir -p ~/Applications
	cp -R $(APP) ~/Applications/
	open ~/Applications/Norm.app

clean:
	rm -rf build
