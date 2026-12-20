const std = @import("std");

const zsl = @import("zsl");

const random = @import("ints.zig").random;

test "shifts: shl" {
    try std.testing.expectEqual(1 << 200, zsl.numeric.shl(1, 200));
    try std.testing.expectEqual(-3 << 70, zsl.numeric.shl(-3, 70));
    try std.testing.expectEqual(@as(u8, 0b1010_0000), zsl.numeric.shl(@as(u8, 0b1111_1010), 4));
    try std.testing.expectEqual(@as(i8, -128), zsl.numeric.shl(@as(i8, 1), 7));

    // Beyond the width so every bit shifted out
    try std.testing.expectEqual(@as(u8, 0), zsl.numeric.shl(@as(u8, 0xff), 8));
    try std.testing.expectEqual(@as(i300, 0), zsl.numeric.shl(@as(i300, -1), 1000));

    // Randomized tests
    var prng = std.Random.DefaultPrng.init(1);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(i300, rng);
        const n = rng.uintLessThan(u16, 300);
        try std.testing.expectEqual(x << @intCast(n), zsl.numeric.shl(x, n));
    }
}

test "shifts: shr" {
    try std.testing.expectEqual(1, zsl.numeric.shr(1 << 200, 200));
    try std.testing.expectEqual(-2, zsl.numeric.shr(-3, 1));
    try std.testing.expectEqual(@as(i8, -1), zsl.numeric.shr(@as(i8, -1), 3));
    try std.testing.expectEqual(@as(u8, 0b1111), zsl.numeric.shr(@as(u8, 0b1111_1010), 4));

    // Beyond the width so every bit shifted out
    try std.testing.expectEqual(@as(u8, 0), zsl.numeric.shr(@as(u8, 0xff), 8));
    try std.testing.expectEqual(@as(i300, -1), zsl.numeric.shr(@as(i300, -5), 1000));
    try std.testing.expectEqual(@as(i300, 0), zsl.numeric.shr(@as(i300, 5), 300));

    // Randomized tests
    var prng: std.Random.DefaultPrng = .init(2);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(i300, rng);
        const n = rng.uintLessThan(u16, 300);
        try std.testing.expectEqual(x >> @intCast(n), zsl.numeric.shr(x, n));
        try std.testing.expectEqual(@divFloor(x, @as(i302, 1) << @intCast(n)), zsl.numeric.shr(x, n));
    }
}
