const std = @import("std");
const project = @import("build.zig");

pub fn build(b: *std.Build) !void {
    if (@typeInfo(@typeInfo(@TypeOf(project.build)).@"fn".return_type.?) == .error_union) {
        try project.build(b);
    } else {
        project.build(b);
    }
    const path = b.option([]const u8, "neotest-runner", "Test runner").?;
    const step = b.top_level_steps.get("test") orelse return error.NoTestStep;
    visit(&step.step, path);
}

fn visit(step: *std.Build.Step, path: []const u8) void {
    if (step.cast(std.Build.Step.Run)) |run| {
        for (step.dependencies.items) |dep| {
            const exe = dep.cast(std.Build.Step.Compile) orelse continue;
            if (exe.kind != .@"test") continue;
            exe.test_runner = .{ .path = .{ .cwd_relative = path }, .mode = .simple };
            run.stdio = .inherit;
        }
    }
    for (step.dependencies.items) |child| visit(child, path);
}
