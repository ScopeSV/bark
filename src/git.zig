const std = @import("std");
const hue = @import("hue");
const Allocator = std.mem.Allocator;
const Io = std.Io;

pub fn statusLabel(alloc: Allocator, status: ?[]const u8, no_color: bool) ![]const u8 {
    const s = status orelse return "";
    if (std.mem.eql(u8, s, " M")) {
        return if (no_color) " [M]" else hue.alloc.paint(alloc, .amber, " [M]");
    }
    if (std.mem.eql(u8, s, "MM")) {
        return if (no_color) " [MM]" else hue.alloc.paint(alloc, .amber, " [MM]");
    }
    if (std.mem.eql(u8, s, "??")) {
        return if (no_color) " [?]" else hue.alloc.paint(alloc, .red200, " [?]");
    }
    if (std.mem.eql(u8, s, " D")) {
        return if (no_color) " [D]" else hue.alloc.paint(alloc, .red, " [D]");
    }
    if (std.mem.eql(u8, s, "A ")) {
        return if (no_color) " [A]" else hue.alloc.paint(alloc, .green, " [A]");
    }
    if (s.len >= 1 and s[0] == 'R') {
        return if (no_color) " [R]" else hue.alloc.paint(alloc, .blue, " [R]");
    }
    return "";
}

pub fn getStatus(alloc: Allocator, io: Io, path: []const u8, no_git_flag: bool) !std.StringHashMap([]const u8) {
    var map = std.StringHashMap([]const u8).init(alloc);
    if (no_git_flag) return map;

    const result = std.process.run(alloc, io, .{
        .argv = &.{ "git", "status", "--porcelain", "--ignored" },
        .cwd = .{ .path = path },
    }) catch return std.StringHashMap([]const u8).init(alloc);

    switch (result.term) {
        .exited => |code| if (code != 0) return map,
        else => return map,
    }

    var lines = std.mem.splitScalar(u8, result.stdout, '\n');
    while (lines.next()) |line| {
        if (line.len < 4) continue;

        const status = line[0..2];
        var file = line[3..];

        if (std.mem.indexOf(u8, file, " -> ")) |arrow| {
            file = file[arrow + 4 ..];
        }

        if (file.len > 0 and file[file.len - 1] == '/') {
            file = file[0 .. file.len - 1];
        }
        try map.put(file, status);
    }

    return map;
}
