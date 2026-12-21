const numeric = @import("../../numeric.zig");

/// Returns the number of trailing zero bits of an integer `x`, i.e., the
/// largest `n` with `2ⁿ` dividing `x`.
///
/// ## Signature
/// ```zig
/// numeric.ctz(x: X) u16
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
///
/// ## Returns
/// `u16`: The number of trailing zero bits of `x`.
pub fn ctz(x: anytype) u16 {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.ctz: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int)
        return comptime blk: {
            if (x == 0)
                @compileError("zsl.numeric.ctz: x must be nonzero, got 0\n");

            var t = if (x < 0) -x else x;
            var n = 0;
            while (t & ((1 << 64) - 1) == 0) : (t >>= 64) n += 64;
            while (t & 1 == 0) : (t >>= 1) n += 1;
            if (n > numeric.highest(u16)) @compileError("zsl.numeric.ctz: x has more than 65535 trailing zeros\n");
            break :blk n;
        };

    return @ctz(x);
}
