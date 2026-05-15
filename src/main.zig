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

const bark = @import("bark");

fn printHelp() void {
    print(
        \\Usage: bark [options] [path] / [path] [options]
        \\
        \\Options:
        \\ --depth N      Max directory depth (default: 1000)
        \\ --size         Show all file sizes
        \\ --all          Show hidden files
        \\ --no-color     Disable colors
        \\ --no-icon      Disable icons
        \\ --no-git       Disable git status
        \\ --gitignored   Show gitignored files
        \\ -- -h, --help  Show this help
        \\
    , .{});
}
fn argMatch(arg: []const u8, long: []const u8, short: []const u8) bool {
    return std.mem.eql(u8, arg, long) or std.mem.eql(u8, arg, short);
}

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
        } else if (argMatch(args[i], "--no-color", "")) {
            opts.noColor = true;
        } else if (argMatch(args[i], "--no-icon", "")) {
            opts.noIcon = true;
        } else if (argMatch(args[i], "--size", "-s")) {
            opts.size = true;
        } else if (argMatch(args[i], "--no-git", "")) {
            opts.noGit = true;
        } else if (argMatch(args[i], "--all", "-a")) {
            opts.showAll = true;
        } else if (argMatch(args[i], "--gitignored", "-gi")) {
            opts.gitIgnored = true;
        } else if (argMatch(args[i], "--help", "-h")) {
            printHelp();
            return error.Help;
        } else {
            opts.path = args[i];
        }
    }

    return opts;
}

test "parseArgs defaults" {
    const args = try parseArgs(&.{"bark"});
    try std.testing.expectEqualStrings(".", args.path);
    try std.testing.expect(args.maxDepth == 1000);
}

test "parseArgs with path" {
    const args = try parseArgs(&.{ "bark", "/bin" });
    try std.testing.expectEqualStrings("/bin", args.path);
}

test "parseArgs with depth" {
    const args = try parseArgs(&.{ "bark", "--depth", "5" });
    try std.testing.expect(args.maxDepth == 5);
}

test "parseArgs depth without value" {
    const result = parseArgs(&.{ "bark", "--depth" });
    try std.testing.expectError(error.MissingDepth, result);
}

test "parseArgs depth with invalid value" {
    const result = parseArgs(&.{ "bark", "--depth", "foo" });
    try std.testing.expectError(error.InvalidDepth, result);
}

pub fn main(init: std.process.Init) !void {
    const alloc: std.mem.Allocator = init.arena.allocator();

    const argsInp = try init.minimal.args.toSlice(alloc);
    const args = parseArgs(argsInp) catch |err| {
        switch (err) {
            error.InvalidDepth => print("Usage: bark [--depth N] [path]\n", .{}),
            error.MissingDepth => print("Error: --depth flag requires a value\n", .{}),
            error.Help => print("\n", .{}),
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
