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
    maxDepth: usize = 1000,
    size: bool = false,
    noColor: bool = false,
    noIcon: bool = false,
    noGit: bool = false,
    showAll: bool = false,
    gitIgnored: bool = false,
    onlyDirs: bool = false,
    onlyFiles: bool = false,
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
    gitStatusMap: std.StringHashMap([]const u8),
    opts: Opts,

    pub fn init(a: Allocator, io: Io, writer: *Writer, opts: Opts) !Printer {
        const summary = try a.create(Summary);
        summary.* = Summary{};
        const gitStatusMap = try git.getStatus(a, io, opts.path, opts.noGit);

        return .{
            .alloc = a,
            .io = io,
            .writer = writer,
            .gitStatusMap = gitStatusMap,
            .summary = summary,
            .opts = opts,
        };
    }

    fn getFullPath(self: Printer, dirPath: []const u8, entry: Dir.Entry) ![]const u8 {
        if (dirPath.len == 0) {
            return entry.name;
        } else {
            return try std.fmt.allocPrint(self.alloc, "{s}/{s}", .{ dirPath, entry.name });
        }
    }

    fn getLineColor(self: Printer, entry: Dir.Entry) ![]const u8 {
        if (self.opts.noColor)
            return entry.name
        else if (entry.kind == .directory)
            return try hue.alloc.paint(self.alloc, .blue400, entry.name)
        else
            return try hue.alloc.paint(self.alloc, .green300, entry.name);
    }

    fn getLineIcon(self: Printer, entry: Dir.Entry) ![]const u8 {
        if (self.opts.noIcon) {
            return "";
        }

        const icon = icons.getIcon(entry);
        if (entry.kind == .directory) {
            if (self.opts.noColor) {
                return icon;
            } else {
                return try hue.alloc.paint(self.alloc, .blue, icon);
            }
        } else {
            if (self.opts.noColor) {
                return icon;
            } else {
                return try hue.alloc.paint(self.alloc, .green400, icon);
            }
        }
    }

    fn getLineConnector(_: Printer, isLast: bool) display.Connector {
        if (isLast) {
            return .last;
        } else {
            return .middle;
        }
    }

    fn checkIsLast(_: Printer, entries: std.ArrayList(Dir.Entry), i: usize) bool {
        return i == entries.items.len - 1;
    }

    fn getLineGitStatus(self: Printer, fullPath: []const u8) ![]const u8 {
        if (self.opts.noGit) return "";
        return try git.statusLabel(self.alloc, self.gitStatusMap.get(fullPath), self.opts.noColor);
    }

    fn shouldSkipLine(self: Printer, gitStatus: ?[]const u8) bool {
        return (!self.opts.gitIgnored and !self.opts.showAll and gitStatus != null and std.mem.eql(u8, gitStatus.?, "!!"));
    }

    fn printTree(self: Printer, dir: Dir, prefix: []const u8, depth: usize, dirPath: []const u8) !void {
        if (depth >= self.opts.maxDepth) return;

        var entries: std.ArrayList(Dir.Entry) = .empty;
        var it = dir.iterate();

        while (try it.next(self.io)) |entry| {
            if (!self.opts.showAll and entry.name[0] == '.') continue;
            try entries.append(self.alloc, .{ .name = try self.alloc.dupe(u8, entry.name), .kind = entry.kind, .inode = entry.inode });
        }

        std.mem.sort(Dir.Entry, entries.items, {}, display.compareEntries);

        for (entries.items, 0..) |entry, i| {
            if (self.opts.onlyDirs and entry.kind != .directory) continue;
            if (self.opts.onlyFiles and entry.kind != .file) continue;
            const fullPath = try self.getFullPath(dirPath, entry);
            const rawGitStatus = self.gitStatusMap.get(fullPath);

            if (self.shouldSkipLine(rawGitStatus orelse "")) continue;

            const gitStatus = try self.getLineGitStatus(fullPath);
            const isLast = self.checkIsLast(entries, i);
            const connector = self.getLineConnector(isLast);
            const icon = try self.getLineIcon(entry);
            const coloredName = try self.getLineColor(entry);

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
                coloredName,
                size,
                gitStatus,
            );

            if (entry.kind == .directory) {
                self.summary.dirs += 1;
                const subDir = dir.openDir(self.io, entry.name, .{ .iterate = true }) catch continue;
                const childPrefix = try std.fmt.allocPrint(self.alloc, "{s}{s}", .{ prefix, connector.prefix() });
                try self.printTree(subDir, childPrefix, depth + 1, fullPath);
            }
        }
    }

    pub fn execute(self: Printer, dir: Dir) !void {
        try self.writer.print("{s}\n", .{self.opts.path});
        try self.printTree(dir, "", 0, "");
        const directoryLabel = if (self.summary.dirs != 1) "directory" else "directories";
        const fileLabel = if (self.summary.files != 1) "file" else "files";

        try self.writer.print("\n{d} {s}, {d} {s}\n", .{ self.summary.dirs, directoryLabel, self.summary.files, fileLabel });
    }
};
