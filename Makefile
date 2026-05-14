build:
	zig build -Doptimize=ReleaseSafe
	cp zig-out/bin/oak ~/.local/bin/
