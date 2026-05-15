.PHONY: build release

build:
	zig build -Doptimize=ReleaseSafe
	cp zig-out/bin/oak ~/.local/bin/

release:
	mkdir -p release
	zig build -Doptimize=ReleaseSafe -Dtarget=x86_64-linux
	cp zig-out/bin/oak release/oak-x86_64-linux
	zig build -Doptimize=ReleaseSafe -Dtarget=aarch64-linux
	cp zig-out/bin/oak release/oak-aarch64-linux
	zig build -Doptimize=ReleaseSafe -Dtarget=x86_64-macos
	cp zig-out/bin/oak release/oak-x86_64-macos
	zig build -Doptimize=ReleaseSafe -Dtarget=aarch64-macos
	cp zig-out/bin/oak release/oak-aarch64-macos
