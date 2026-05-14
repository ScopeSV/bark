const std = @import("std");
const Writer = std.Io.Writer;
const Dir = std.Io.Dir;

pub const Connector = enum {
    middle,
    last,

    pub fn str(self: Connector) []const u8 {
        return switch (self) {
            .middle => "├── ",
            .last => "└── ",
        };
    }

    pub fn prefix(self: Connector) []const u8 {
        return switch (self) {
            .middle => "│   ",
            .last => "    ",
        };
    }
};

pub const Color = enum {
    blue,
    green,
    reset,

    pub fn str(self: Color) []const u8 {
        return switch (self) {
            .blue => "\x1b[34m",
            .green => "\x1b[32m",
            .reset => "\x1b[0m",
        };
    }
};

pub fn compareEntries(_: void, a: Dir.Entry, b: Dir.Entry) bool {
    const aIsDir = a.kind == .directory;
    const bIsDir = b.kind == .directory;
    if (aIsDir != bIsDir) return aIsDir;
    return std.mem.order(u8, a.name, b.name) == .lt;
}

test "directories sort before files" {
    const dir_entry: Dir.Entry = .{ .name = "src", .kind = .directory, .inode = 0 };
    const file_entry: Dir.Entry = .{ .name = "main.zig", .kind = .file, .inode = 0 };
    try std.testing.expect(compareEntries({}, dir_entry, file_entry) == true);
    try std.testing.expect(compareEntries({}, file_entry, dir_entry) == false);
}

test "alphabetical within same kind" {
    const a: Dir.Entry = .{ .name = "alpha.zig", .kind = .file, .inode = 0 };
    const b: Dir.Entry = .{ .name = "beta.zig", .kind = .file, .inode = 0 };
    try std.testing.expect(compareEntries({}, a, b) == true);
    try std.testing.expect(compareEntries({}, b, a) == false);
}

pub fn printEntry(
    writer: *Writer,
    prefix: []const u8,
    connector: []const u8,
    color: []const u8,
    icon: []const u8,
    name: []const u8,
    size: []const u8,
    gitStatus: []const u8,
) !void {
    try writer.print(
        "{s}{s}{s}{s}{s}{s}{s}{s}\n",
        .{
            prefix,
            connector,
            color,
            icon,
            name,
            size,
            gitStatus,
            Color.reset.str(),
        },
    );
}
