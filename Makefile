PREFIX ?= $(HOME)/.local
BIN := $(PREFIX)/bin/hitap

.PHONY: build test install uninstall size clean

build:
	swift build -c release -Xswiftc -Osize

test:
	swift test

# Installs the binary, registers the LaunchAgent, creates the config if missing.
install: build
	install -d $(PREFIX)/bin
	install -m 755 .build/release/hitap $(BIN)
	strip -x $(BIN)
	$(BIN) install

uninstall:
	-$(BIN) uninstall
	rm -f $(BIN)

size: build
	@cp .build/release/hitap /tmp/hitap-size && strip -x /tmp/hitap-size && ls -lh /tmp/hitap-size | awk '{print $$5}'

clean:
	rm -rf .build
