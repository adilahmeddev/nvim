const std = @import("std");
const testing = std.testing;
const print = std.debug.print;
const options = @import("options.zig");

pub fn main(init: std.process.Init.Minimal) void {
    const io = std.Io.Threaded.global_single_threaded.io();
    var failures: usize = 0;
    for (@import("builtin").test_functions) |t| {
        if (options.filter.len > 0 and !std.mem.eql(u8, t.name, options.filter)) continue;
        print("\nNEOTEST-BEGIN {s}\n", .{t.name});
        const start = std.Io.Timestamp.now(io, .awake);
        testing.allocator_instance = .init(std.heap.page_allocator, .{});
        testing.io_instance = .init(testing.allocator, .{ .argv0 = .init(init.args), .environ = init.environ });
        testing.environ = init.environ;
        testing.log_level = .warn;
        var status: enum { passed, skipped, failed } = .passed;
        t.func() catch |err| {
            if (err == error.SkipZigTest) {
                status = .skipped;
            } else {
                status = .failed;
                print("error: {s}\n", .{@errorName(err)});
                if (@errorReturnTrace()) |trace| std.debug.dumpErrorReturnTrace(trace);
            }
        };
        testing.io_instance.deinit();
        if (testing.allocator_instance.deinit() != 0) {
            print("std.testing.allocator leaked memory\n", .{});
            status = .failed;
        }
        if (status == .failed) failures += 1;
        const elapsed = start.durationTo(.now(io, .awake)).toNanoseconds();
        print("\nNEOTEST-END {s} {d}\n", .{ @tagName(status), elapsed });
    }
    if (failures > 0) std.process.exit(1);
}
