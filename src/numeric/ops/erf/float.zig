const numeric = @import("../../../numeric.zig");

pub fn erf(x: anytype) @TypeOf(x) {
    const X: type = @TypeOf(x);

    return switch (X) {
        f16 => numeric.cast(f16, erf32(numeric.cast(f32, x))),
        f32 => erf32(x),
        f64 => erf64(x),
        f80 => numeric.cast(f80, erf128(numeric.cast(f128, x))),
        f128 => erf128(x),
        else => unreachable,
    };
}

// Translation of:
// https://github.com/JuliaMath/openlibm/blob/master/src/s_erff.c
//
// Original copyright notice:
// Conversion to float by Ian Lance Taylor, Cygnus Support, ian@cygnus.com.
//
// ====================================================
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.
// ====================================================
fn erf32(x: f32) f32 {
    const hx: i32 = @bitCast(x);
    const ix: i32 = hx & 0x7fffffff;

    if (ix >= 0x7f800000) { // erf(nan) = nan, erf(±inf) = ±1
        const i: i32 = @bitCast((@as(u32, @bitCast(hx)) >> 31) << 1);
        return (1 - numeric.cast(f32, i)) + 1 / x;
    }

    if (ix < 0x3f580000) { // |x| < 0.84375
        if (ix < 0x38800000) { // |x| < 2**-14
            if (ix < 0x04000000) // |x| < 0x1p-119
                return (8 * x + 1.0270333290e+0 * x) / 8; // Avoid spurious underflow

            return x + 1.2837916613e-1 * x;
        }

        const z: f32 = x * x;
        const r: f32 = 1.28379166e-1 + z *
            (-3.36030394e-1 + z *
                -1.86260219e-3);
        const s: f32 = 1.0 + z *
            (3.12324286e-1 + z *
                (2.16070302e-2 + z *
                    -1.98859419e-3));
        const y: f32 = r / s;
        return x + x * y;
    }

    if (ix < 0x3fa00000) { // 0.84375 <= |x| < 1.25
        const s: f32 = numeric.abs(x) - 1.0;
        const P: f32 = 3.64939137e-6 + s *
            (4.15109694e-1 + s *
                (-1.65179938e-1 + s *
                    1.10914491e-1));
        const Q: f32 = 1.0 + s *
            (6.02074385e-1 + s *
                (5.35934687e-1 + s *
                    (1.68576106e-1 + s *
                        5.62181212e-2)));
        return if (hx >= 0) 8.42697144e-1 + P / Q else -8.42697144e-1 - P / Q;
    }

    if (ix >= 0x40800000) // inf > |x| >= 4
        return if (hx >= 0) 1.0 else -1.0;

    const xx: f32 = numeric.abs(x);
    const s: f32 = 1.0 / (xx * xx);
    var R: f32 = undefined;
    var S: f32 = undefined;
    if (ix < 0x4036db6e) { // |x| < 1/0.35
        R = -9.87132732e-3 + s *
            (-5.53605914e-1 + s *
                (-2.17589188e+0 + s *
                    -1.43268085e+0));
        S = 1.0 + s *
            (5.45995426e+0 + s *
                (6.69798088e+0 + s *
                    (1.43113089e+0 + s *
                        -5.77397496e-2)));
    } else { // |x| >= 1/0.35
        R = -9.86494310e-3 + s *
            (-6.25171244e-1 + s *
                (-6.16498327e+0 + s *
                    (-1.66696873e+1 + s *
                        -9.53764343e+0)));
        S = 1.0 + s *
            (1.26884899e+1 + s *
                (4.51839523e+1 + s *
                    (4.72810211e+1 + s *
                        8.93033314e+0)));
    }

    // |x| with the low 13 bits of the mantissa cleared, so that z² is exact.
    const z: f32 = @bitCast(@as(u32, @bitCast(ix)) & 0xffffe000);
    const r: f32 = numeric.exp(-z * z - 0.5625) * numeric.exp((z - xx) * (z + xx) + R / S);
    return if (hx >= 0) 1.0 - r / xx else r / xx - 1.0;
}

// Translation of:
// https://github.com/JuliaMath/openlibm/blob/master/src/s_erf.c
//
// Original copyright notice:
// ====================================================
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.
// ====================================================
fn erf64(x: f64) f64 {
    const hx: i32 = @bitCast(@as(u32, @truncate(@as(u64, @bitCast(x)) >> 32)));
    const ix: i32 = hx & 0x7fffffff;

    if (ix >= 0x7ff00000) { // erf(nan) = nan, erf(±inf) = ±1
        const i: i32 = @bitCast((@as(u32, @bitCast(hx)) >> 31) << 1);
        return (1 - numeric.cast(f64, i)) + 1 / x;
    }

    if (ix < 0x3feb0000) { // |x| < 0.84375
        if (ix < 0x3e300000) { // |x| < 2**-28
            if (ix < 0x00800000)
                return 0.125 * (8.0 * x + 1.02703333676410069053e+0 * x); // Avoid underflow

            return x + 1.28379167095512586316e-1 * x;
        }

        const z: f64 = x * x;
        const r: f64 = 1.28379167095512558561e-1 + z *
            (-3.25042107247001499370e-1 + z *
                (-2.84817495755985104766e-2 + z *
                    (-5.77027029648944159157e-3 + z *
                        -2.37630166566501626084e-5)));
        const s: f64 = 1.0 + z *
            (3.97917223959155352819e-1 + z *
                (6.50222499887672944485e-2 + z *
                    (5.08130628187576562776e-3 + z *
                        (1.32494738004321644526e-4 + z *
                            -3.96022827877536812320e-6))));
        const y: f64 = r / s;
        return x + x * y;
    }

    if (ix < 0x3ff40000) { // 0.84375 <= |x| < 1.25
        const s: f64 = numeric.abs(x) - 1.0;
        const P: f64 = -2.36211856075265944077e-3 + s *
            (4.14856118683748331666e-1 + s *
                (-3.72207876035701323847e-1 + s *
                    (3.18346619901161753674e-1 + s *
                        (-1.10894694282396677476e-1 + s *
                            (3.54783043256182359371e-2 + s *
                                -2.16637559486879084300e-3)))));
        const Q: f64 = 1.0 + s *
            (1.06420880400844228286e-1 + s *
                (5.40397917702171048937e-1 + s *
                    (7.18286544141962662868e-2 + s *
                        (1.26171219808761642112e-1 + s *
                            (1.36370839120290507362e-2 + s *
                                1.19844998467991074170e-2)))));
        return if (hx >= 0) 8.45062911510467529297e-1 + P / Q else -8.45062911510467529297e-1 - P / Q;
    }

    if (ix >= 0x40180000) // inf > |x| >= 6
        return if (hx >= 0) 1.0 else -1.0;

    const xx: f64 = numeric.abs(x);
    const s: f64 = 1.0 / (xx * xx);
    var R: f64 = undefined;
    var S: f64 = undefined;
    if (ix < 0x4006db6e) { // |x| < 1/0.35
        R = -9.86494403484714822705e-3 + s *
            (-6.93858572707181764372e-1 + s *
                (-1.05586262253232909814e+1 + s *
                    (-6.23753324503260060396e+1 + s *
                        (-1.62396669462573470355e+2 + s *
                            (-1.84605092906711035994e+2 + s *
                                (-8.12874355063065934246e+1 + s *
                                    -9.81432934416914548592e+0))))));
        S = 1.0 + s *
            (1.96512716674392571292e+1 + s *
                (1.37657754143519042600e+2 + s *
                    (4.34565877475229228821e+2 + s *
                        (6.45387271733267880336e+2 + s *
                            (4.29008140027567833386e+2 + s *
                                (1.08635005541779435134e+2 + s *
                                    (6.57024977031928170135e+0 + s *
                                        -6.04244152148580987438e-2)))))));
    } else { // |x| >= 1/0.35
        R = -9.86494292470009928597e-3 + s *
            (-7.99283237680523006574e-1 + s *
                (-1.77579549177547519889e+1 + s *
                    (-1.60636384855821916062e+2 + s *
                        (-6.37566443368389627722e+2 + s *
                            (-1.02509513161107724954e+3 + s *
                                -4.83519191608651397019e+2)))));
        S = 1.0 + s *
            (3.03380607434824582924e+1 + s *
                (3.25792512996573918826e+2 + s *
                    (1.53672958608443695994e+3 + s *
                        (3.19985821950859553908e+3 + s *
                            (2.55305040643316442583e+3 + s *
                                (4.74528541206955367215e+2 + s *
                                    -2.24409524465858183362e+1))))));
    }

    // |x| with the low word cleared, so that z² is exact.
    const z: f64 = @bitCast(@as(u64, @bitCast(xx)) & 0xffffffff00000000);
    const r: f64 = numeric.exp(-z * z - 0.5625) * numeric.exp((z - xx) * (z + xx) + R / S);
    return if (hx >= 0) 1.0 - r / xx else r / xx - 1.0;
}

// Translation of:
// https://github.com/JuliaMath/openlibm/blob/master/ld128/s_erfl.c
//
// Original copyright notice:
// ====================================================
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.
// ====================================================
//
// Copyright (c) 2008 Stephen L. Moshier <steve@moshier.net>
//
// Permission to use, copy, modify, and distribute this software for any
// purpose with or without fee is hereby granted, provided that the above
// copyright notice and this permission notice appear in all copies.
//
// THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
// WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
// MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
// ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
// WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
// ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
// OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
fn erf128(x: f128) f128 {
    const sign: i32 = @bitCast(@as(u32, @truncate(@as(u128, @bitCast(x)) >> 96)));
    const ix: i32 = sign & 0x7fffffff;

    if (ix >= 0x7fff0000) { // erf(nan) = nan, erf(±inf) = ±1
        const i: i32 = @bitCast((@as(u32, @bitCast(sign)) >> 31) << 1);
        return numeric.cast(f128, 1 - i) + 1 / x;
    }

    if (ix >= 0x3fff0000) // |x| >= 1
        return 1 - numeric.erfc(x);

    var a: f128 = numeric.abs(x);
    const z: f128 = x * x;
    var y: f128 = undefined;
    if (ix < 0x3ffec000) { // |x| < 0.875
        if (ix < 0x3fc60000) { // |x| < 2**-57
            if (ix < 0x00080000) // Avoid underflow
                return 0.125 * (8.0 * x + efx8 * x);

            return x + efx * x;
        }

        y = a + a * neval(z, &TN1) / deval(z, &TD1);
    } else {
        a = a - 1.0;
        y = erf_const + neval(a, &TN2) / deval(a, &TD2);
    }

    return if (sign < 0) -y else y;
}

/// Evaluates `p[n] xⁿ + p[n - 1] xⁿ⁻¹ + ... + p[0]`, with `n = p.len - 1`.
fn neval(x: f128, comptime p: []const f128) f128 {
    var y: f128 = p[p.len - 1];
    comptime var i = p.len - 1;
    inline while (i > 0) {
        i -= 1;
        y = y * x + p[i];
    }

    return y;
}

/// Evaluates `xⁿ⁺¹ + p[n] xⁿ + p[n - 1] xⁿ⁻¹ + ... + p[0]`, with
/// `n = p.len - 1`.
fn deval(x: f128, comptime p: []const f128) f128 {
    var y: f128 = p[p.len - 1] + x;
    comptime var i = p.len - 1;
    inline while (i > 0) {
        i -= 1;
        y = y * x + p[i];
    }

    return y;
}

// 2/sqrt(pi) - 1
const efx: f128 = 1.2837916709551257389615890312154517168810e-1;
// 8 * (2/sqrt(pi) - 1)
const efx8: f128 = 1.0270333367641005911692712249723613735048e0;
// erf(x)  = x  + x R(x^2)
// 0 <= x <= 7/8
// Peak relative error 1.8e-35
const TN1: [9]f128 = .{
    -3.858252324254637124543172907442106422373e10,
    9.580319248590464682316366876952214879858e10,
    1.302170519734879977595901236693040544854e10,
    2.922956950426397417800321486727032845006e9,
    1.764317520783319397868923218385468729799e8,
    1.573436014601118630105796794840834145120e7,
    4.028077380105721388745632295157816229289e5,
    1.644056806467289066852135096352853491530e4,
    3.390868480059991640235675479463287886081e1,
};
const TD1: [9]f128 = .{
    -3.005357030696532927149885530689529032152e11,
    -1.342602283126282827411658673839982164042e11,
    -2.777153893355340961288511024443668743399e10,
    -3.483826391033531996955620074072768276974e9,
    -2.906321047071299585682722511260895227921e8,
    -1.653347985722154162439387878512427542691e7,
    -6.245520581562848778466500301865173123136e5,
    -1.402124304177498828590239373389110545142e4,
    -1.209368072473510674493129989468348633579e2,
};
// erf(z+1)  = erf_const + P(z)/Q(z)
// -.125 <= z <= 0
// Peak relative error 7.3e-36
const erf_const: f128 = 0.845062911510467529296875;
const TN2: [9]f128 = .{
    -4.088889697077485301010486931817357000235e1,
    7.157046430681808553842307502826960051036e3,
    -2.191561912574409865550015485451373731780e3,
    2.180174916555316874988981177654057337219e3,
    2.848578658049670668231333682379720943455e2,
    1.630362490952512836762810462174798925274e2,
    6.317712353961866974143739396865293596895e0,
    2.450441034183492434655586496522857578066e1,
    5.127662277706787664956025545897050896203e-1,
};
const TD2: [9]f128 = .{
    1.731026445926834008273768924015161048885e4,
    1.209682239007990370796112604286048173750e4,
    1.160950290217993641320602282462976163857e4,
    5.394294645127126577825507169061355698157e3,
    2.791239340533632669442158497532521776093e3,
    8.989365571337319032943005387378993827684e2,
    2.974016493766349409725385710897298069677e2,
    6.148192754590376378740261072533527271947e1,
    1.178502892490738445655468927408440847480e1,
};
