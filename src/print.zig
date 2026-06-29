const std = @import("std");
const hue = @import("hue");

const Allocator = std.mem.Allocator;
const Io = std.Io;
const Writer = std.Io.Writer;
const git = @import("git.zig");

const Dir = std.Io.Dir;
const display = @import("display.zig");
const icons = @import("icons.zig");

pub const Opts = struct {
    path: []const u8 = ".",
    max_depth: usize = 1000,
    size: bool = false,
    no_color: bool = false,
    no_icon: bool = false,
    no_git: bool = false,
    show_all: bool = false,
    git_ignored: bool = false,
    only_dirs: bool = false,
    only_files: bool = false,
    pattern: []const u8 = "",
};

const Summary = struct {
    dirs: usize = 0,
    files: usize = 0,
};

fn formatSize(alloc: Allocator, size: u64) ![]const u8 {
    if (size < 1024) return std.fmt.allocPrint(alloc, " {d}B", .{size});
    if (size < 1024 * 1024) return std.fmt.allocPrint(alloc, " {d:.1}K", .{@as(f64, @floatFromInt(size)) / 1024.0});
    if (size < 1024 * 1024 * 1024) return std.fmt.allocPrint(alloc, " {d:.1}M", .{@as(f64, @floatFromInt(size)) / (1024.0 * 1024.0)});
    return std.fmt.allocPrint(alloc, " {d:.1}G", .{@as(f64, @floatFromInt(size)) / (1024.0 * 1024.0 * 1024.0)});
}

pub const Printer = struct {
    alloc: Allocator,
    io: Io,
    writer: *Writer,
    summary: *Summary,
    git_status_map: std.StringHashMap([]const u8),
    opts: Opts,

    pub fn init(a: Allocator, io: Io, writer: *Writer, opts: Opts) !Printer {
        const summary = try a.create(Summary);
        summary.* = Summary{};
        const git_status_map = try git.getStatus(a, io, opts.path, opts.no_git);

        return .{
            .alloc = a,
            .io = io,
            .writer = writer,
            .git_status_map = git_status_map,
            .summary = summary,
            .opts = opts,
        };
    }

    fn getFullPath(self: Printer, dir_path: []const u8, entry: Dir.Entry) ![]const u8 {
        if (dir_path.len == 0) {
            return entry.name;
        } else {
            return try std.fmt.allocPrint(self.alloc, "{s}/{s}", .{ dir_path, entry.name });
        }
    }

    fn getLineColor(self: Printer, entry: Dir.Entry) ![]const u8 {
        if (self.opts.no_color)
            return entry.name
        else if (entry.kind == .directory)
            return try hue.alloc.paint(self.alloc, .blue400, entry.name)
        else
            return try hue.alloc.paint(self.alloc, .green300, entry.name);
    }

    fn getLineIcon(self: Printer, entry: Dir.Entry) ![]const u8 {
        if (self.opts.no_icon) {
            return "";
        }

        const icon = icons.getIcon(entry);
        if (entry.kind == .directory) {
            if (self.opts.no_color) {
                return icon;
            } else {
                return try hue.alloc.paint(self.alloc, .blue, icon);
            }
        } else {
            if (self.opts.no_color) {
                return icon;
            } else {
                return try hue.alloc.paint(self.alloc, .green400, icon);
            }
        }
    }

    fn getLineConnector(_: Printer, is_last: bool) display.Connector {
        if (is_last) {
            return .last;
        } else {
            return .middle;
        }
    }

    fn checkIsLast(_: Printer, entries: std.ArrayList(Dir.Entry), i: usize) bool {
        return i == entries.items.len - 1;
    }

    fn getLineGitStatus(self: Printer, full_path: []const u8) ![]const u8 {
        if (self.opts.no_git) return "";
        return try git.statusLabel(self.alloc, self.git_status_map.get(full_path), self.opts.no_color);
    }

    fn shouldSkipLine(self: Printer, git_status: ?[]const u8) bool {
        return (!self.opts.git_ignored and !self.opts.show_all and git_status != null and std.mem.eql(u8, git_status.?, "!!"));
    }

    fn shouldIncludeEntry(self: Printer, entry: Dir.Entry, git_status: ?[]const u8) bool {
        if (!self.opts.show_all and entry.name[0] == '.') return false;
        if (self.opts.only_dirs and entry.kind != .directory) return false;
        if (self.opts.only_files and entry.kind != .file) return false;
        if (self.shouldSkipLine(git_status orelse "")) return false;

        return true;
    }

    fn matchPattern(pattern: []const u8, value: []const u8) bool {
        if (pattern.len == 0) return value.len == 0;
        if (pattern[0] == '*') {
            return matchPattern(pattern[1..], value) or (value.len > 0 and matchPattern(pattern, value[1..]));
        }

        if (value.len == 0) return false;

        return pattern[0] == value[0] and matchPattern(pattern[1..], value[1..]);
    }

    fn entryMatchesPattern(self: Printer, full_path: []const u8, entry: Dir.Entry) bool {
        return matchPattern(self.opts.pattern, entry.name) or matchPattern(self.opts.pattern, full_path);
    }

    fn dirContainsPattern(self: Printer, dir: Dir, depth: usize, dir_path: []const u8) !bool {
        if (depth >= self.opts.max_depth) return false;

        var it = dir.iterate();

        while (try it.next(self.io)) |entry| {
            if (!self.opts.show_all and entry.name[0] == '.') continue;

            const full_path = try self.getFullPath(dir_path, entry);
            if (self.entryMatchesPattern(full_path, entry)) return true;
            if (entry.kind == .directory) {
                const sub_dir = dir.openDir(self.io, entry.name, .{ .iterate = true }) catch continue;

                if (try self.dirContainsPattern(sub_dir, depth + 1, full_path)) {
                    return true;
                }
            }
        }
        return false;
    }

    fn printTree(self: Printer, dir: Dir, prefix: []const u8, depth: usize, dir_path: []const u8) !void {
        if (depth >= self.opts.max_depth) return;

        var entries: std.ArrayList(Dir.Entry) = .empty;
        var it = dir.iterate();

        while (try it.next(self.io)) |entry| {
            if (!self.opts.show_all and entry.name[0] == '.') continue;
            try entries.append(self.alloc, .{ .name = try self.alloc.dupe(u8, entry.name), .kind = entry.kind, .inode = entry.inode });
        }

        std.mem.sort(Dir.Entry, entries.items, {}, display.compareEntries);

        var visible_entries: std.ArrayList(Dir.Entry) = .empty;
        for (entries.items) |entry| {
            const full_path = try self.getFullPath(dir_path, entry);
            const raw_git_status = self.git_status_map.get(full_path);
            if (!self.shouldIncludeEntry(entry, raw_git_status)) continue;

            if (self.opts.pattern.len > 0 and !self.entryMatchesPattern(full_path, entry)) {
                if (entry.kind != .directory) continue;

                const sub_dir = dir.openDir(self.io, entry.name, .{ .iterate = true }) catch continue;
                if (!try self.dirContainsPattern(
                    sub_dir,
                    depth + 1,
                    full_path,
                )) continue;
            }

            try visible_entries.append(self.alloc, entry);
        }

        for (visible_entries.items, 0..) |entry, i| {
            const full_path = try self.getFullPath(dir_path, entry);
            const git_status = try self.getLineGitStatus(full_path);
            const is_last = self.checkIsLast(visible_entries, i);
            const connector = self.getLineConnector(is_last);
            const icon = try self.getLineIcon(entry);
            const colored_name = try self.getLineColor(entry);

            var size: []const u8 = "";

            if (entry.kind == .file) {
                self.summary.files += 1;
                if (self.opts.size) {
                    const stat = try dir.statFile(self.io, entry.name, .{});
                    size = try formatSize(self.alloc, stat.size);
                }
            }

            try display.printEntry(
                self.writer,
                prefix,
                connector.str(),
                icon,
                colored_name,
                size,
                git_status,
            );

            if (entry.kind == .directory) {
                self.summary.dirs += 1;
                const sub_dir = dir.openDir(self.io, entry.name, .{ .iterate = true }) catch continue;
                const child_prefix = try std.fmt.allocPrint(self.alloc, "{s}{s}", .{ prefix, connector.prefix() });
                try self.printTree(sub_dir, child_prefix, depth + 1, full_path);
            }
        }
    }

    pub fn execute(self: Printer, dir: Dir) !void {
        try self.writer.print("{s}\n", .{self.opts.path});
        try self.printTree(dir, "", 0, "");
        const directory_label = if (self.summary.dirs != 1) "directory" else "directories";
        const file_label = if (self.summary.files != 1) "file" else "files";

        try self.writer.print("\n{d} {s}, {d} {s}\n", .{ self.summary.dirs, directory_label, self.summary.files, file_label });
    }
};

test "pattern matching supports star wildcard" {
    try std.testing.expect(Printer.matchPattern("*", "test"));
    try std.testing.expect(Printer.matchPattern("t*", "test"));
    try std.testing.expect(Printer.matchPattern("*t", "test"));
    try std.testing.expect(Printer.matchPattern("te*t", "test"));
    try std.testing.expect(!Printer.matchPattern("te*t", "tes"));
    try std.testing.expect(Printer.matchPattern("*.zig", "build.zig"));
    try std.testing.expect(Printer.matchPattern("*bu*", "build.zig"));
    try std.testing.expect(Printer.matchPattern("bu*", "build.zig"));
    try std.testing.expect(Printer.matchPattern("build.*", "build.zig"));
    try std.testing.expect(!Printer.matchPattern("*zig", "build.ziggad"));

    try std.testing.expect(!Printer.matchPattern("*bu", "build.zig"));
    try std.testing.expect(!Printer.matchPattern("*.zon", "build.zig"));
    try std.testing.expect(!Printer.matchPattern("te*t", "mordi"));
}
