const numeric = @import("../../numeric.zig");

/// Returns the number of bits of the magnitude of an integer `x`, i.e., the `n`
/// of `2ⁿ⁻¹ ≤ |x| < 2ⁿ`, or `0` for zero.
///
/// ## Signature
/// ```zig
/// numeric.bitLength(x: X) u16
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
///
/// ## Returns
/// `u16`: The number of bits of `|x|`.
pub fn bitLength(x: anytype) u16 {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.bitLength: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int)
        return comptime blk: {
            var t = if (x < 0) -x else x;
            var n = 0;
            while (t >= 1 << 64) : (t >>= 64) n += 64;
            while (t > 0) : (t >>= 1) n += 1;
            if (n > numeric.highest(u16)) @compileError("zsl.numeric.bitLength: x has more than 65535 bits\n");
            break :blk n;
        };

    const a = @abs(x);
    return @typeInfo(@TypeOf(a)).int.bits - @clz(a);
}
