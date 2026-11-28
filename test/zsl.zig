const std = @import("std");

const zsl = @import("zsl");

pub inline fn expectApproxEqAbs(expected: anytype, actual: anytype, tolerance: anytype) !void {
    if (expected != actual)
        try std.testing.expectApproxEqAbs(expected, actual, tolerance);
}

pub fn randomNumber(comptime N: type, rand: std.Random) N {
    return zsl.numeric.cast(
        N,
        if (comptime zsl.meta.isComplex(N))
            zsl.cf64{ .re = rand.float(f64), .im = rand.float(f64) }
        else
            rand.float(f64),
    );
}

pub fn deinit(allocator: std.mem.Allocator, value: anytype) void {
    const V: type = zsl.meta.Child(@TypeOf(value));

    switch (comptime zsl.meta.domain(V)) {
        .numeric => {},
        .vector => switch (comptime zsl.meta.vectorType(V)) {
            .static => {},
            else => value.deinit(allocator),
        },
        .matrix => switch (comptime zsl.meta.matrixStorage(V)) {
            .static => {},
            else => value.deinit(allocator),
        },
        else => value.deinit(allocator),
    }
}
