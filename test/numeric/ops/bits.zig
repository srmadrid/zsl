const std = @import("std");

const zsl = @import("zsl");

const random = @import("ints.zig").random;

test "bits: bitLength" {
    try std.testing.expectEqual(0, zsl.numeric.bitLength(0));
    try std.testing.expectEqual(1, zsl.numeric.bitLength(-1));
    try std.testing.expectEqual(65, zsl.numeric.bitLength(1 << 64));
    try std.testing.expectEqual(200, zsl.numeric.bitLength((1 << 200) - 1));
    try std.testing.expectEqual(@as(u16, 0), zsl.numeric.bitLength(@as(u8, 0)));
    try std.testing.expectEqual(@as(u16, 8), zsl.numeric.bitLength(@as(i8, -128)));
    try std.testing.expectEqual(@as(u16, 7), zsl.numeric.bitLength(@as(i8, 127)));
    try std.testing.expectEqual(@as(u16, 1000), zsl.numeric.bitLength(@as(u1000, 1) << 999));

    var prng = std.Random.DefaultPrng.init(1);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(i300, rng);
        const a = @abs(x);
        try std.testing.expectEqual(@as(u16, 300 - @clz(a)), zsl.numeric.bitLength(x));
    }
}

test "bits: clz" {
    try std.testing.expectEqual(@as(u16, 8), zsl.numeric.clz(@as(u8, 0)));
    try std.testing.expectEqual(@as(u16, 0), zsl.numeric.clz(@as(i8, -1)));
    try std.testing.expectEqual(@as(u16, 1), zsl.numeric.clz(@as(i8, 127)));
    try std.testing.expectEqual(@as(u16, 999), zsl.numeric.clz(@as(u1000, 1)));

    try std.testing.expectEqual(@as(u16, 1), zsl.numeric.clz(0));
    try std.testing.expectEqual(@as(u16, 0), zsl.numeric.clz(1 << 200));
    try std.testing.expectEqual(@as(u16, 0), zsl.numeric.clz(-5));

    var prng = std.Random.DefaultPrng.init(4);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(u300, rng);
        try std.testing.expectEqual(@as(u16, @clz(x)), zsl.numeric.clz(x));
        try std.testing.expectEqual(zsl.numeric.bitSize(x) - zsl.numeric.clz(x), zsl.numeric.bitLength(x));
    }
}

test "bits: ctz" {
    try std.testing.expectEqual(0, zsl.numeric.ctz(1));
    try std.testing.expectEqual(3, zsl.numeric.ctz(-8));
    try std.testing.expectEqual(130, zsl.numeric.ctz(3 << 130));
    try std.testing.expectEqual(@as(u16, 8), zsl.numeric.ctz(@as(u8, 0)));
    try std.testing.expectEqual(@as(u16, 7), zsl.numeric.ctz(@as(i8, -128)));
    try std.testing.expectEqual(@as(u16, 999), zsl.numeric.ctz(@as(u1000, 1) << 999));

    var prng = std.Random.DefaultPrng.init(2);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(i300, rng);
        if (x == 0) continue;
        const n = zsl.numeric.ctz(x);

        try std.testing.expect(@rem(x, @as(i302, 1) << @intCast(n)) == 0);
        try std.testing.expect(@rem(x, @as(i302, 1) << @intCast(n + 1)) != 0);
    }
}

test "bits: nextPowerOfTwo" {
    try std.testing.expectEqual(1, zsl.numeric.nextPowerOfTwo(0));
    try std.testing.expectEqual(1, zsl.numeric.nextPowerOfTwo(-5));
    try std.testing.expectEqual(1, zsl.numeric.nextPowerOfTwo(1));
    try std.testing.expectEqual(1 << 100, zsl.numeric.nextPowerOfTwo((1 << 99) + 1));
    try std.testing.expectEqual(@as(u8, 128), zsl.numeric.nextPowerOfTwo(@as(u8, 65)));
    try std.testing.expectEqual(@as(u8, 64), zsl.numeric.nextPowerOfTwo(@as(u8, 64)));
    try std.testing.expectEqual(@as(i8, 64), zsl.numeric.nextPowerOfTwo(@as(i8, 33)));

    var prng = std.Random.DefaultPrng.init(3);
    const rng = prng.random();
    for (0..200) |_| {
        const x = random(u299, rng) | 1;
        const p = zsl.numeric.nextPowerOfTwo(x);
        try std.testing.expectEqual(@as(u299, 1) << @intCast(zsl.numeric.bitLength(p) - 1), p);
        try std.testing.expect(p >= x and p / 2 < x);
    }
}
