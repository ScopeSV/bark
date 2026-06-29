const std = @import("std");
const Dir = std.Io.Dir;

const eql = std.mem.eql;

const icon_map = std.StaticStringMap([]const u8).initComptime(.{
    // Programming languages
    .{ ".zig", "\u{e6a9} " },
    .{ ".zon", "\u{e6a9} " },
    .{ ".go", "\u{e627} " },
    .{ ".rs", "\u{e7a8} " },
    .{ ".js", "\u{e74e} " },
    .{ ".ts", "\u{e628} " },
    .{ ".py", "\u{e73c} " },
    .{ ".c", "\u{e61e} " },
    .{ ".cpp", "\u{e61f} " },
    .{ ".h", "\u{e622} " },
    .{ ".hpp", "\u{e623} " },
    .{ ".java", "\u{e738} " },
    .{ ".kt", "\u{e628} " },
    .{ ".swift", "\u{e629} " },
    .{ ".dart", "\u{e627} " },
    .{ ".php", "\u{e73d} " },
    .{ ".rb", "\u{e73b} " },
    .{ ".lua", "\u{e620} " },
    .{ ".sh", "\u{e615} " },
    .{ ".html", "\u{e736} " },
    .{ ".css", "\u{e749} " },
    .{ ".sql", "\u{e8b0} " },

    // Data formats and config files
    .{ ".json", "\u{e60b} " },
    .{ ".yaml", "\u{e6a8} " },
    .{ ".yml", "\u{e6a8} " },
    .{ ".toml", "\u{e6b2} " },
    .{ ".xml", "\u{f05c0} " },

    // Text files and documents
    .{ ".pdf", "\u{e6b0} " },
    .{ ".doc", "\u{e6b1} " },
    .{ ".docx", "\u{e6b1} " },
    .{ ".xls", "\u{e6b1} " },
    .{ ".xlsx", "\u{e6b1} " },
    .{ ".ppt", "\u{e6b1} " },
    .{ ".pptx", "\u{e6b1} " },
    .{ ".md", "\u{e73e} " },
    .{ ".txt", "\u{f15c} " },
    .{ ".log", "\u{f15c} " },
    .{ ".csv", "\u{eefc} " },

    // System files and scripts
    .{ ".bat", "\u{e615} " },
    .{ ".ps1", "\u{e615} " },
    .{ ".exe", "\u{e615} " },
    .{ ".zip", "\u{e6b3} " },
    .{ ".tar", "\u{e6b3} " },
    .{ ".gz", "\u{e6b3} " },
    .{ ".bz2", "\u{e6b3} " },
    .{ ".7z", "\u{e6b3} " },
    .{ ".rar", "\u{e6b3} " },

    // Media files
    .{ ".mp3", "\u{e6b4} " },
    .{ ".wav", "\u{e6b4} " },
    .{ ".mp4", "\u{e6b5} " },
    .{ ".mkv", "\u{e6b5} " },
    .{ ".avi", "\u{e6b5} " },
    .{ ".mov", "\u{e6b5} " },
    .{ ".flac", "\u{e6b4} " },
    .{ ".ogg", "\u{e6b4} " },

    // Images
    .{ ".png", "\u{f03e} " },
    .{ ".jpg", "\u{f03e} " },
    .{ ".jpeg", "\u{f03e} " },
    .{ ".gif", "\u{f03e} " },
    .{ ".bmp", "\u{f03e} " },
});

pub fn getIcon(entry: Dir.Entry) []const u8 {
    if (entry.kind == .directory) return "\u{f07b} ";
    const ext = std.fs.path.extension(entry.name);

    if (eql(u8, entry.name, "Makefile")) return "\u{e615} ";
    if (eql(u8, entry.name, "Dockerfile")) return "\u{e7b0} ";
    if (eql(u8, entry.name, "LICENSE")) return "\u{e60a} ";

    return icon_map.get(ext) orelse "\u{f15b} ";
}

test "getIcon returns zig icon for .zig files" {
    const entry = Dir.Entry{ .name = "main.zig", .kind = .file, .inode = 0 };
    std.testing.expectEqualStrings("\u{e6a9} ", getIcon(entry));
}

test "getIcon returns directory icon for directories" {
    const entry = Dir.Entry{ .name = "src", .kind = .directory, .inode = 0 };
    std.testing.expectEqualStrings("\u{f07b} ", getIcon(entry));
}

test "getIcon returns default icon for unknown file types" {
    const entry = Dir.Entry{ .name = "unknown.xyz", .kind = .file, .inode = 0 };
    std.testing.expectEqualStrings("\u{f15b} ", getIcon(entry));
}
