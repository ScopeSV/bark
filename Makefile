.PHONY: build release

build:
	zig build -Doptimize=ReleaseSafe
	cp zig-out/bin/bark ~/.local/bin/

release:
	mkdir -p release
	zig build -Doptimize=ReleaseSafe -Dtarget=x86_64-linux
	cp zig-out/bin/bark release/bark-x86_64-linux
	zig build -Doptimize=ReleaseSafe -Dtarget=aarch64-linux
	cp zig-out/bin/bark release/bark-aarch64-linux
	zig build -Doptimize=ReleaseSafe -Dtarget=x86_64-macos
	cp zig-out/bin/bark release/bark-x86_64-macos
	zig build -Doptimize=ReleaseSafe -Dtarget=aarch64-macos
	cp zig-out/bin/bark release/bark-aarch64-macos

checksums:
	sha256sum release/bark-x86_64-macos release/bark-aarch64-macos
	sha256sum release/bark-x86_64-linux release/bark-aarch64-linux
