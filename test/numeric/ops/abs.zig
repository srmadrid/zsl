const std = @import("std");

const zsl = @import("zsl");

test "abs: signed integers give unsigned ones" {
    inline for (.{ i1, i8, i17, i64, i300 }) |X| {
        const U: type = @Int(.unsigned, @typeInfo(X).int.bits);
        try std.testing.expectEqual(U, zsl.numeric.Abs(X));

        const low: X = zsl.numeric.lowest(X);
        try std.testing.expectEqual(@as(U, 1 << (@typeInfo(X).int.bits - 1)), zsl.numeric.abs(low));
        try std.testing.expectEqual(@as(U, 1 << (@typeInfo(X).int.bits - 1)), zsl.numeric.abs1(low));
    }

    // The square has one more bit of room.
    try std.testing.expectEqual(@as(u8, 225), zsl.numeric.abs2(@as(i8, -15)));
}

test "abs: the type of the other numerics" {
    try std.testing.expectEqual(bool, zsl.numeric.Abs(bool));
    try std.testing.expectEqual(u32, zsl.numeric.Abs(u32));
    try std.testing.expectEqual(f64, zsl.numeric.Abs(f64));
    try std.testing.expectEqual(f32, zsl.numeric.Abs(zsl.numeric.cf32));
    try std.testing.expectEqual(7, zsl.numeric.abs(-7));
    try std.testing.expectEqual(@as(u32, 7), zsl.numeric.abs(@as(u32, 7)));
}
