const std = @import("std");

const numeric = @import("../../numeric.zig");

/// Returns the smallest power of two not less than an integer `x`, i.e., `2ⁿ`
/// with `n = ⌈log₂(x)⌉` for `x ≥ 1`, and `1` for `x ≤ 1`. The power must fit in
/// the type of `x`.
///
/// ## Signature
/// ```zig
/// numeric.nextPowerOfTwo(x: X) X
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
///
/// ## Returns
/// `@TypeOf(x)`: The smallest power of two `≥ x`.
pub fn nextPowerOfTwo(x: anytype) @TypeOf(x) {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.nextPowerOfTwo: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int) {
        if (x <= 1) return 1;
        return 1 << numeric.bitLength(x - 1);
    }

    if (x <= 1)
        return 1;

    const n = numeric.bitLength(numeric.sub(x, 1));
    std.debug.assert(n < @typeInfo(X).int.bits);
    return @as(X, 1) << @intCast(n);
}
