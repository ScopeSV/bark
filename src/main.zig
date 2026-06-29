const std = @import("std");
const pluck = @import("pluck");
const icons = @import("icons.zig");

const printer = @import("print.zig");
const Printer = printer.Printer;

const Io = std.Io;
const Dir = std.Io.Dir;
const print = std.debug.print;
const Allocator = std.mem.Allocator;
const Writer = std.Io.Writer;

const bark = @import("bark");

test {
    _ = @import("print.zig");
}

fn runBark(ctx: pluck.Context) !void {
    var buf: [4096]u8 = undefined;
    var file_writer = std.Io.File.stdout().writer(ctx.io, &buf);
    var stdout = &file_writer.interface;

    const path = if (ctx.argStr("path").len > 0) ctx.argStr("path") else ".";

    const dir = Dir.cwd().openDir(ctx.io, path, .{ .iterate = true }) catch {
        std.debug.print("Error: '{s}' is not a valid directory\n", .{path});
        return;
    };

    const opts = printer.Opts{
        .path = path,
        .max_depth = if (ctx.argInt("depth") > 0) ctx.argInt("depth") else 1000,
        .no_color = ctx.argBool("no-color"),
        .no_icon = ctx.argBool("no-icon"),
        .size = ctx.argBool("size"),
        .no_git = ctx.argBool("no-git"),
        .show_all = ctx.argBool("all"),
        .git_ignored = ctx.argBool("gitignored"),
        .only_dirs = ctx.argBool("only-dirs"),
        .only_files = ctx.argBool("only-files"),
        .pattern = ctx.argStr("pattern"),
    };

    const p = try Printer.init(ctx.alloc, ctx.io, stdout, opts);
    try p.execute(dir);
    try stdout.flush();
}

pub fn main(init: std.process.Init) !void {
    const alloc: std.mem.Allocator = init.arena.allocator();
    const args_inp = try init.minimal.args.toSlice(alloc);

    const config = pluck.Config{
        .name = "Bark",
        .desc = "",
        .user_args = args_inp,
        .flags = &.{
            .{
                .desc = "Set max directory depth (default: 1000)",
                .long = "--depth",
                .short = "",
                .type = .Int,
            },
            .{
                .desc = "Disables colors",
                .long = "--no-color",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Disables icons",
                .long = "--no-icon",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Show file sizes",
                .long = "--size",
                .short = "-s",
                .type = .Bool,
            },
            .{
                .desc = "Disables git status",
                .long = "--no-git",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Show all files",
                .long = "--all",
                .short = "-a",
                .type = .Bool,
            },
            .{
                .desc = "Show gitignored files",
                .long = "--gitignored",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Only show directories, hide files",
                .long = "--only-dirs",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Only show files, hide directories. Will only list files in the specified directory",
                .long = "--only-files",
                .short = "",
                .type = .Bool,
            },
            .{
                .desc = "Match on pattern. ex --pattern *.zig",
                .long = "--pattern",
                .short = "-p",
                .type = .Str,
            },
        },
        .positionals = &.{.{
            .desc = "Path to list (default: current directory)",
            .name = "path",
        }},
        .run = &runBark,
    };

    pluck.run(alloc, init.io, config) catch |err| {
        switch (err) {
            error.MissingValue => print("Error: Flag requires a value\n", .{}),
            error.UnknownArg => print("Error: Unknown argument\n", .{}),
            else => print("Error: {}\n", .{err}),
        }
        return;
    };
}
