const numeric = @import("../../../numeric.zig");

pub fn erfinv(x: anytype) @TypeOf(x) {
    const X: type = @TypeOf(x);

    return switch (X) {
        f16, f32 => numeric.cast(X, erfinv64(numeric.cast(f64, x))),
        f64 => refine(f64, x, erfinv64(x), 1),
        f80 => numeric.cast(f80, refine(f128, numeric.cast(f128, x), numeric.cast(f128, erfinv64(numeric.cast(f64, x))), 2)),
        f128 => refine(f128, x, numeric.cast(f128, erfinv64(numeric.cast(f64, x))), 2),
        else => unreachable,
    };
}

/// Halley iterations on `erf(y) = x`. For `|x| > 1/2` the residual is computed
/// through `erfc` to avoid the cancellation of `erf(y) - x` close to `±1`.
fn refine(comptime T: type, x: T, y0: T, iterations: usize) T {
    if (numeric.isNan(y0) or numeric.isInf(y0) or y0 == 0)
        return y0;

    const a: T = numeric.abs(x);
    var y: T = numeric.abs(y0);
    const two_over_sqrt_pi: T = 2 / numeric.sqrt(numeric.pi(T));

    for (0..iterations) |_| {
        const f: T = if (a <= 0.5)
            numeric.erf(y) - a
        else
            (1 - a) - numeric.erfc(y);
        const df: T = two_over_sqrt_pi * numeric.exp(-y * y);

        if (df == 0)
            break;

        y -= f / (df + y * f); // f'' = -2 y f'
    }

    return numeric.copysign(y, x);
}

// Rational approximations of the normal quantile from Wichura, "Algorithm
// AS 241: The percentage points of the normal distribution", Applied
// Statistics 37 (1988), accurate to about 1 part in 10¹⁶, applied as
// erfinv(x) = Φ⁻¹((1 + x) / 2) / √2. Both q = x / 2 and min(p, 1 - p) =
// (1 - |x|) / 2 are computed exactly from x.
fn erfinv64(x: f64) f64 {
    const ax: f64 = numeric.abs(x);

    if (numeric.isNan(x) or ax > 1)
        return numeric.nan(f64);

    if (ax == 1)
        return numeric.copysign(numeric.inf(f64), x);

    if (x == 0)
        return x;

    const q: f64 = x / 2;
    var z: f64 = undefined;

    if (numeric.abs(q) <= 0.425) {
        const r: f64 = 0.180625 - q * q;
        z = q * (((((((2.5090809287301226727e+3 * r + 3.3430575583588128105e+4) * r + 6.7265770927008700853e+4) * r +
            4.5921953931549871457e+4) * r + 1.3731693765509461125e+4) * r + 1.9715909503065514427e+3) * r +
            1.3314166789178437745e+2) * r + 3.3871328727963666080e+0) /
            (((((((5.2264952788528545610e+3 * r + 2.8729085735721942674e+4) * r + 3.9307895800092710610e+4) * r +
                2.1213794301586595867e+4) * r + 5.3941960214247511077e+3) * r + 6.8718700749205790830e+2) * r +
                4.2313330701600911252e+1) * r + 1.0);
    } else {
        var r: f64 = numeric.sqrt(-numeric.ln((1 - ax) / 2));

        if (r <= 5) {
            r -= 1.6;
            z = (((((((7.74545014278341407640e-4 * r + 2.27238449892691845833e-2) * r + 2.41780725177450611770e-1) * r +
                1.27045825245236838258e+0) * r + 3.64784832476320460504e+0) * r + 5.76949722146069140550e+0) * r +
                4.63033784615654529590e+0) * r + 1.42343711074968357734e+0) /
                (((((((1.05075007164441684324e-9 * r + 5.47593808499534494600e-4) * r + 1.51986665636164571966e-2) * r +
                    1.48103976427480074590e-1) * r + 6.89767334985100004550e-1) * r + 1.67638483018380384940e+0) * r +
                    2.05319162663775882187e+0) * r + 1.0);
        } else {
            r -= 5;
            z = (((((((2.01033439929228813265e-7 * r + 2.71155556874348757815e-5) * r + 1.24266094738807843860e-3) * r +
                2.65321895265761230930e-2) * r + 2.96560571828504891230e-1) * r + 1.78482653991729133580e+0) * r +
                5.46378491116411436990e+0) * r + 6.65790464350110377720e+0) /
                (((((((2.04426310338993978564e-15 * r + 1.42151175831644588870e-7) * r + 1.84631831751005468180e-5) * r +
                    7.86869131145613259100e-4) * r + 1.48753612908506148525e-2) * r + 1.36929880922735805310e-1) * r +
                    5.99832206555887937690e-1) * r + 1.0);
        }

        z = numeric.copysign(z, q);
    }

    return z / 1.41421356237309504880168872420969808; // √2
}
