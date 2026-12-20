const numeric = @import("../../numeric.zig");

/// Returns `x · 2ⁿ` for an integer `x`, with the bits shifted beyond its width
/// lost.
///
/// ## Signature
/// ```zig
/// numeric.shl(x: X, n: u16) X
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
/// * `n` (`u16`): The number of bits to shift by.
///
/// ## Returns
/// `@TypeOf(x)`: `x` shifted left by `n` bits, `x · 2ⁿ`.
pub fn shl(x: anytype, n: u16) @TypeOf(x) {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.shl: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int)
        return x << n;

    if (n >= @typeInfo(X).int.bits)
        return 0;

    return x << @intCast(n);
}

/// Returns `⌊x/2ⁿ⌋` for an integer `x` by shifting it right by `n` bits, or `0`
/// or `−1` for `n` at least the width.
///
/// ## Signature
/// ```zig
/// numeric.shr(x: X, n: u16) X
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
/// * `n` (`u16`): The number of bits to shift by.
///
/// ## Returns
/// `@TypeOf(x)`: `x` shifted right by `n` bits, `⌊x/2ⁿ⌋`.
pub fn shr(x: anytype, n: u16) @TypeOf(x) {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.shr: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int)
        return x >> n;

    if (n >= @typeInfo(X).int.bits)
        return if (x < 0) -1 else 0;

    return x >> @intCast(n);
}
