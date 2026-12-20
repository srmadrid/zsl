const std = @import("std");

pub fn random(comptime T: type, rng: std.Random) T {
    const bits = @typeInfo(T).int.bits;
    const U: type = @Int(.unsigned, bits);

    var u: U = 0;
    var i: usize = 0;
    while (i < (bits + 63) / 64) : (i += 1) {
        u = (if (comptime bits > 64) u << 64 else 0) | @as(U, @truncate(rng.int(u64)));
    }

    const len = rng.uintAtMost(u16, bits);
    if (len == 0) return 0;
    if (len < bits) u >>= @intCast(bits - len);
    return @bitCast(u);
}
