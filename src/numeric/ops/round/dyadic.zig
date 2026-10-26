const std = @import("std");

const numeric = @import("../../../numeric.zig");

pub fn round(x: anytype, comptime mode: enum { floor, ceil, trunc, round }) @TypeOf(x) {
    const X: type = @TypeOf(x);

    const mantissa_bits = @typeInfo(X.Mantissa).int.bits;

    if (numeric.isNan(x) or numeric.isInf(x) or numeric.isZero(x) or x.exponent >= 0)
        return x; // x = mantissa * 2^exponent is already integral

    const frac_bits = -@as(X.WideExponent, x.exponent);

    if (frac_bits >= mantissa_bits) { // 0 < |x| < 1
        const away = switch (mode) {
            .floor => !x.positive,
            .ceil => x.positive,
            .trunc => false,
            // |x| ≥ 1/2 iff mantissa ≥ 2^(frac_bits - 1)
            .round => frac_bits == mantissa_bits and (x.mantissa >> (mantissa_bits - 1)) != 0,
        };

        return signed(X, if (away) 1 else 0, x.positive);
    }

    const shift: std.math.Log2Int(X.Mantissa) = @intCast(frac_bits);
    const int_part: X.Mantissa = x.mantissa >> shift;
    const frac_part: X.Mantissa = x.mantissa & ((@as(X.Mantissa, 1) << shift) - 1);

    const away = switch (mode) {
        .floor => !x.positive and frac_part != 0,
        .ceil => x.positive and frac_part != 0,
        .trunc => false,
        .round => (frac_part >> (shift - 1)) != 0,
    };

    // int_part < 2^(mantissa_bits - shift) ≤ 2^(mantissa_bits - 1), so the
    // increment cannot overflow.
    return signed(X, int_part + @intFromBool(away), x.positive);
}

fn signed(comptime X: type, magnitude: X.Mantissa, positive: bool) X {
    var r = X.initValue(magnitude);
    r.positive = positive;
    return r;
}
