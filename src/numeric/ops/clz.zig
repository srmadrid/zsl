const numeric = @import("../../numeric.zig");

/// Returns the number of leading zero bits of an integer `x` in its width.
///
/// ## Signature
/// ```zig
/// numeric.clz(x: X) u16
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The integer.
///
/// ## Returns
/// `u16`: The number of leading zero bits of `x`.
pub fn clz(x: anytype) u16 {
    const X: type = @TypeOf(x);

    comptime if (X != comptime_int and @typeInfo(X) != .int)
        @compileError("zsl.numeric.clz: x must be an integer, got\n\tx: " ++ @typeName(X) ++ "\n");

    if (comptime X == comptime_int) {
        if (x < 0) return 0;
        return comptime numeric.bitSize(x) - numeric.bitLength(x);
    }

    return @clz(x);
}
