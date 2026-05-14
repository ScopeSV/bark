const std = @import("std");
const Allocator = std.mem.Allocator;
const Io = std.Io;

pub fn statusLabel(status: ?[]const u8, noColor: bool) []const u8 {
    const s = status orelse return "";
    if (std.mem.eql(u8, s, " M")) {
        return if (noColor) " [M]" else " \x1b[33m[M]\x1b[0m";
    }
    if (std.mem.eql(u8, s, "??")) {
        return if (noColor) " [?]" else " \x1b[31m[?]\x1b[0m";
    }
    if (std.mem.eql(u8, s, "A ")) {
        return if (noColor) " [A]" else " \x1b[32m[A]\x1b[0m";
    }
    if (std.mem.eql(u8, s, " D")) {
        return if (noColor) " [D]" else " \x1b[31m[D]\x1b[0m";
    }
    if (std.mem.eql(u8, s, "MM")) {
        return if (noColor) " [MM]" else " \x1b[33m[MM]\x1b[0m";
    }
    return "";
}

pub fn getStatus(alloc: Allocator, io: Io, path: []const u8) !std.StringHashMap([]const u8) {
    const result = std.process.run(alloc, io, .{
        .argv = &.{ "git", "status", "--porcelain" },
        .cwd = .{ .path = path },
    }) catch return std.StringHashMap([]const u8).init(alloc);

    var map = std.StringHashMap([]const u8).init(alloc);

    switch (result.term) {
        .exited => |code| if (code != 0) return map,
        else => return map,
    }

    var lines = std.mem.splitScalar(u8, result.stdout, '\n');
    while (lines.next()) |line| {
        if (line.len < 4) continue;
        const status = line[0..2];
        const file = line[3..];
        try map.put(file, status);
    }

    return map;
}
