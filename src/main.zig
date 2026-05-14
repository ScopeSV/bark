const std = @import("std");
const icons = @import("icons.zig");
const display = @import("display.zig");
const printer = @import("print.zig");
const Printer = printer.Printer;

const Io = std.Io;
const Dir = std.Io.Dir;
const print = std.debug.print;
const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;

const tree = @import("tree");

pub fn parseArgs(args: []const []const u8) !printer.Opts {
    var opts: printer.Opts = .{};

    var i: usize = 1;
    while (i < args.len) : (i += 1) {
        if (std.mem.eql(u8, args[i], "--depth")) {
            i += 1;
            if (i >= args.len) {
                return error.MissingDepth;
            }
            opts.maxDepth = std.fmt.parseInt(usize, args[i], 10) catch {
                return error.InvalidDepth;
            };
        } else if (std.mem.eql(u8, args[i], "--no-color")) {
            opts.noColor = true;
        } else if (std.mem.eql(u8, args[i], "--no-icon")) {
            opts.noIcon = true;
        } else if (std.mem.eql(u8, args[i], "--size")) {
            opts.size = true;
        } else if (std.mem.eql(u8, args[i], "--no-git")) {
            opts.noGit = true;
        } else if (std.mem.eql(u8, args[i], "--all")) {
            opts.showAll = true;
        } else {
            opts.path = args[i];
        }
    }

    return opts;
}

test "parseArgs defaults" {
    const args = try parseArgs(&.{"tree"});
    try std.testing.expectEqualStrings(".", args.path);
    try std.testing.expect(args.maxDepth == 1000);
}

test "parseArgs with path" {
    const args = try parseArgs(&.{ "tree", "/bin" });
    try std.testing.expectEqualStrings("/bin", args.path);
}

test "parseArgs with depth" {
    const args = try parseArgs(&.{ "tree", "--depth", "5" });
    try std.testing.expect(args.maxDepth == 5);
}

test "parseArgs depth without value" {
    const result = parseArgs(&.{ "tree", "--depth" });
    try std.testing.expectError(error.MissingDepth, result);
}

test "parseArgs depth with invalid value" {
    const result = parseArgs(&.{ "tree", "--depth", "foo" });
    try std.testing.expectError(error.InvalidDepth, result);
}

pub fn main(init: std.process.Init) !void {
    const alloc: std.mem.Allocator = init.arena.allocator();

    const argsInp = try init.minimal.args.toSlice(alloc);
    const args = parseArgs(argsInp) catch |err| {
        switch (err) {
            error.InvalidDepth => print("Usage: tree [--depth N] [path]\n", .{}),
            error.MissingDepth => print("Error: --depth flag requires a value\n", .{}),
        }
        return;
    };

    var buf: [4096]u8 = undefined;
    var fileWriter = std.Io.File.stdout().writer(init.io, &buf);

    const dir = Dir.cwd().openDir(init.io, args.path, .{ .iterate = true }) catch {
        std.debug.print("Error: '{s}' is not a valid directory\n", .{args.path});
        return;
    };

    var stdout = &fileWriter.interface;

    const p = try Printer.init(alloc, init.io, stdout, args);
    try p.execute(dir);

    try stdout.flush();
}
