const std = @import("std");

const meta = @import("../meta.zig");

const numeric = @import("../numeric.zig");

/// The concept of the numeric contract, for the shared helpers.
pub const concept: meta.contract.Concept = .{
    .decl_name = "zsl_numeric",
    .noun = "a custom numeric type",
    .declaration = .{ "zsl.numeric.Scalar(", ")" },
    .namespace = "zsl.numeric.contract",
};

// The shared helpers (see `meta.contract.Helpers`).
const helpers = meta.contract.Helpers(concept);
pub const implements = helpers.implements;
pub const Declared = helpers.Declared;
pub const declared = helpers.declared;
pub const provides = helpers.provides;
pub const function = helpers.function;
pub const lookup = helpers.lookup;
pub const reportMissing = helpers.reportMissing;
pub const require = helpers.require;

/// The type of the `to` function: `fn (comptime U: type, x: T) U`.
///
/// ## Arguments
/// * `T` (`comptime type`): The type.
///
/// ## Returns
/// `type`: The type of the `to` function.
pub fn To(comptime T: type) type {
    return @TypeOf(struct {
        fn to(comptime U: type, x: T) U {
            _ = x;
            unreachable;
        }
    }.to);
}

/// The numeric contract of the real scalar type `T`.
///
/// Every numeric operation can be provided as a function, with only the core
/// being mandatory: `from`, `add`, and at least one of `sub` and `neg` (each is
/// derived from the other). Every other operation is optional. When absent, zsl
/// derives it from the functions that are present, as documented on each field,
/// or, if it cannot, a function needing it stops compilation naming the
/// function to add (and its alternatives).
///
/// ## Arguments
/// * `T` (`comptime type`): The implementing type.
///
/// ## Returns
/// `type`: The type `numeric.Scalar(T)`.
pub fn Scalar(comptime T: type) type {
    return struct {
        pub const concept = numeric.contract.concept;
        pub const Implementor = T;

        /// The mandatory core beyond the required fields: one of `sub` and
        /// `neg`.
        ///
        /// ## Arguments
        /// * `c` (`comptime numeric.Scalar(T)`): The declared contract.
        ///
        /// ## Returns
        /// `void`
        pub fn validate(comptime c: numeric.Scalar(T)) void {
            if (c.sub == null and c.neg == null)
                @compileError("zsl.numeric.contract: `" ++ @typeName(T) ++ ".zsl_numeric` must provide `sub` or `neg` (zsl derives each from the other).\n");
        }

        // Traits

        /// The values are integers, so that rounding is the identity, `div` is
        /// integer division (truncating), and floats do not coerce to `T`.
        integral: bool = false,
        /// The values are never negative.
        unsigned: bool = false,
        /// The type used to accumulate many values of `T` without overflow or
        /// precision loss.
        Accumulator: type = T,

        // Conversion

        /// Required. Converts a value of another numeric type to `T`. zsl may
        /// call it with any real numeric value when an operation mixes `T` with
        /// another type and in `numeric.cast(T, value)`.
        from: fn (anytype) T,
        /// Converts `x` to the builtin real numeric type `U` (an integer, a
        /// float or a `Dyadic`). Called from `numeric.cast(U, x)`. Without it,
        /// `T` cannot be converted to builtin types.
        to: ?To(T) = null,
        /// Returns the common type of `T` and `Other` (the result type of mixed
        /// operations), or `null` to use zsl's rule: `T` absorbs builtin
        /// numbers (except floats, if `T` is integral), and becomes
        /// `numeric.Complex(T)` with builtin complexes.
        Coerce: ?fn (comptime Other: type) ?type = null,

        // Constants

        /// The additive identity. Derived: `from(0)`.
        zero: ?T = null,
        /// The multiplicative identity. Derived: `from(1)`.
        one: ?T = null,
        /// Largest finite value.
        highest: ?T = null,
        /// Smallest (most negative) finite value.
        lowest: ?T = null,
        /// Smallest positive value.
        smallest: ?T = null,
        /// Machine epsilon, the gap between 1 and the next value.
        eps: ?T = null,
        /// Positive infinity.
        inf: ?T = null,
        /// A quiet NaN.
        nan: ?T = null,
        /// `π`.
        pi: ?T = null,
        /// `τ = 2π`.
        tau: ?T = null,
        /// Euler's number `e`.
        e: ?T = null,
        /// The golden ratio `φ`.
        phi: ?T = null,
        /// The Euler–Mascheroni constant `γ`.
        egamma: ?T = null,
        /// Catalan's constant `G`.
        catalan: ?T = null,
        /// Apéry's constant `ζ(3)`.
        apery: ?T = null,
        /// `ln(2)`.
        ln2: ?T = null,
        /// `ln(10)`.
        ln10: ?T = null,
        /// `log₂(e)`.
        log2e: ?T = null,
        /// `log₁₀(e)`.
        log10e: ?T = null,
        /// `√2`.
        sqrt2: ?T = null,
        /// `√3`.
        sqrt3: ?T = null,
        /// `1/√2`.
        invSqrt2: ?T = null,
        /// `1/π`.
        invPi: ?T = null,
        /// `√π`.
        sqrtPi: ?T = null,
        /// `1/√π`.
        invSqrtPi: ?T = null,
        /// `√2π`.
        sqrt2Pi: ?T = null,
        /// `1/√2π`.
        invSqrt2Pi: ?T = null,
        /// `ln(π)`.
        lnPi: ?T = null,
        /// `ln(√2π)`.
        lnSqrt2Pi: ?T = null,
        /// `π/180`.
        degree: ?T = null,
        /// The omega constant `Ω = W(1)`.
        omega: ?T = null,

        // Arithmetic

        /// Required. `x + y`.
        add: fn (T, T) T,
        /// `x - y`. Derived: `add(x, neg(y))`. At least one of `sub` and `neg`
        /// is required.
        sub: ?fn (T, T) T = null,
        /// `-x`. Derived: `sub(0, x)`. At least one of `sub` and `neg` is
        /// required.
        neg: ?fn (T) T = null,
        /// `x · y`. Without it, values of `T` cannot be multiplied.
        mul: ?fn (T, T) T = null,
        /// `x/y` (truncating, for integral types). Without it, values of `T`
        /// cannot be divided.
        div: ?fn (T, T) T = null,
        /// `x · y + z`. Derived: `add(mul(x, y), z)`.
        fma: ?fn (T, T, T) T = null,

        // Comparison

        /// `x == y`. Derived from `ne`, `order`, `le`, `ge`, `lt` or `gt` (the
        /// last two give `!(x < y) and !(y < x)`, which is wrong for NaN: types
        /// with NaN should provide `eq`, `ne` or `order`).
        eq: ?fn (T, T) bool = null,
        /// `x ≠ y`. Derived: `!eq(x, y)`.
        ne: ?fn (T, T) bool = null,
        /// `x < y`. Derived from `gt`, `order`, `le` or `ge`.
        lt: ?fn (T, T) bool = null,
        /// `x ≤ y`. Derived from `ge`, or `lt` and `eq`.
        le: ?fn (T, T) bool = null,
        /// `x > y`. Derived: `lt(y, x)`.
        gt: ?fn (T, T) bool = null,
        /// `x ≥ y`. Derived from `le`, or `lt` and `eq`.
        ge: ?fn (T, T) bool = null,
        /// The order of `x` and `y`. Derived from `lt` and `eq`.
        order: ?fn (T, T) std.math.Order = null,
        /// The larger of `x` and `y`. Derived from `lt`.
        max: ?fn (T, T) T = null,
        /// The smaller of `x` and `y`. Derived from `lt`.
        min: ?fn (T, T) T = null,

        // Basic

        /// `|x|` (also `numeric.abs1(x)`). Derived: `if (x < 0) -x else x`.
        abs: ?fn (T) T = null,
        /// `|x|² = x · x`. Derived: `x · x`.
        abs2: ?fn (T) T = null,
        /// The sign of `x` (`-1`, `0` or `1`). Derived from `lt`.
        sign: ?fn (T) T = null,
        /// `|x|` with the sign of `y`. Derived from `abs` and `lt`.
        copysign: ?fn (T, T) T = null,

        // Rounding

        /// Largest integer `≤ x`.
        floor: ?fn (T) T = null,
        /// Smallest integer `≥ x`.
        ceil: ?fn (T) T = null,
        /// `x` rounded towards zero.
        trunc: ?fn (T) T = null,
        /// `x` rounded to the nearest integer, halfway cases away from zero.
        round: ?fn (T) T = null,
        /// `x − y · trunc(x/y)`, the remainder of the truncated division.
        /// Derived from `trunc` (exactly for zsl's types).
        rem: ?fn (T, T) T = null,
        /// `x − y · ⌊x/y⌋`, the remainder with the sign of `y`. Derived from
        /// `floor`.
        mod: ?fn (T, T) T = null,

        // Exponential and power

        /// `eˣ`. Derived: `pow(e, x)`.
        exp: ?fn (T) T = null,
        /// `ln(x)`. Derived: `2 · atanh((x - 1)/(x + 1))`.
        ln: ?fn (T) T = null,
        /// `xʸ`. Derived: `exp(y · ln(x))`.
        pow: ?fn (T, T) T = null,
        /// `√x`. Derived: `pow(x, 1/2)`, or `exp(ln(x)/2)`.
        sqrt: ?fn (T) T = null,
        /// `∛x`. Derived: `sign(x)·|x|¹ᐟ³`.
        cbrt: ?fn (T) T = null,
        /// `x^(1/n)`, the degree first. Derived: Newton's iteration from
        /// `pow(|x|, 1/n)`.
        root: ?fn (i32, T) T = null,
        /// `√(x² + y²)`. Derived: `√(x · x + y · y)`.
        hypot: ?fn (T, T) T = null,
        /// `x · 2ⁿ`. Derived: `x · 2ⁿ` (non-integral types).
        scale2: ?fn (T, isize) T = null,
        /// `2ˣ`. Derived: `exp(x · ln(2))`.
        exp2: ?fn (T) T = null,
        /// `10ˣ`. Derived: `exp(x · ln(10))`.
        exp10: ?fn (T) T = null,
        /// `eˣ − 1`. Derived: `exp(x) − 1`, or its series near zero.
        expm1: ?fn (T) T = null,
        /// `ln(1 + x)`. Derived: `ln(1 + x)`, or its series near zero.
        ln1p: ?fn (T) T = null,
        /// `log₂(x)`. Derived: `ln(x)/ln(2)`.
        log2: ?fn (T) T = null,
        /// `log₁₀(x)`. Derived: `ln(x)/ln(10)`.
        log10: ?fn (T) T = null,
        /// `log_b(x)`, the base first. Derived: `ln(x)/ln(b)`.
        log: ?fn (T, T) T = null,
        /// The logistic function `1/(1 + e⁻ˣ)`. Derived from `exp`.
        logistic: ?fn (T) T = null,
        /// The logit `ln(x/(1 − x))`. Derived from `ln`.
        logit: ?fn (T) T = null,
        /// `ln(1 + eˣ)`. Derived from `exp` and `ln1p`.
        ln1pexp: ?fn (T) T = null,

        // Trigonometric

        /// `sin(x)`. Derived: `cos(x - π/2)` or from `tan` (half-angle
        /// formula).
        sin: ?fn (T) T = null,
        /// `cos(x)`. Derived: `sin(x + π/2)` or from `tan` (half-angle
        /// formula).
        cos: ?fn (T) T = null,
        /// `tan(x)`. Derived: `sin(x)/cos(x)`.
        tan: ?fn (T) T = null,
        /// `sin(πx)`. Derived: `sin(π · r)` for `x` reduced exactly.
        sinpi: ?fn (T) T = null,
        /// `cos(πx)`. Derived: `cos(π · r)` for `x` reduced exactly.
        cospi: ?fn (T) T = null,
        /// `tan(πx)`. Derived: `sinpi(x)/cospi(x)`.
        tanpi: ?fn (T) T = null,
        /// `sin(x)/x` (`1` at `0`). Derived from `sin`.
        sinc: ?fn (T) T = null,
        /// `asin(x)`. Derived: `π/2 - acos(x)` or `atan(x/√(1 - x²))`.
        asin: ?fn (T) T = null,
        /// `acos(x)`. Derived: `π/2 - asin(x)`.
        acos: ?fn (T) T = null,
        /// `atan(x)`. Derived from `atan2`, `asin` or `acos`.
        atan: ?fn (T) T = null,
        /// The angle of the point `(x, y)`, called as `atan2(y, x)`. Derived
        /// from `atan` (or what `atan` is derived from).
        atan2: ?fn (T, T) T = null,

        // Hyperbolic

        /// `sinh(x)`. Derived: `(eˣ - e⁻ˣ)/2`.
        sinh: ?fn (T) T = null,
        /// `cosh(x)`. Derived: `(eˣ + e⁻ˣ)/2`.
        cosh: ?fn (T) T = null,
        /// `tanh(x)`. Derived from `exp`.
        tanh: ?fn (T) T = null,
        /// `asinh(x)`. Derived: `ln(x + √(x² + 1))`.
        asinh: ?fn (T) T = null,
        /// `acosh(x)`. Derived: `ln(x + √(x + 1) · √(x - 1))`.
        acosh: ?fn (T) T = null,
        /// `atanh(x)`. Derived: `ln((1 + x)/(1 - x))/2`.
        atanh: ?fn (T) T = null,

        // Classification

        /// Whether `x` is zero. Derived: `eq(x, 0)`.
        isZero: ?fn (T) bool = null,
        /// Whether `x` is NaN. Derived: never.
        isNan: ?fn (T) bool = null,
        /// Whether `x` is infinite. Derived: never.
        isInf: ?fn (T) bool = null,
        /// The number of bits of `x`. Derived: `8 * @sizeOf(T)`.
        bitSize: ?fn (T) u16 = null,

        // Random

        /// A uniform sample in `[0, 1)`. Derived: `from(prng.float(f64))`.
        standardUniform: ?fn (std.Random) T = null,
    };
}

/// The type a mixed operation on `X` and `Y` is computed in when at least one
/// of them is a custom numeric type (`numeric.Coerce(X, Y)`), or `null` when
/// neither is. The numeric operations take the contract path exactly when it is
/// not `null`, converting the operands to it first:
///
/// ```zig
/// if (comptime numeric.contract.Custom(X, Y)) |C| {
///     if (comptime X != C or Y != C)
///         return numeric.add(numeric.cast(C, x), numeric.cast(C, y));
///
///     return numeric.contract.function("zsl.numeric.add", C, "add")(x, y);
/// }
/// ```
///
/// ## Arguments
/// * `X` (`comptime type`): The type of the left operand.
/// * `Y` (`comptime type`): The type of the right operand.
///
/// ## Returns
/// `?type`: The type a mixed operation on `X` and `Y` is computed in.
pub fn Custom(comptime X: type, comptime Y: type) ?type {
    return comptime if (implements(X) or implements(Y)) numeric.Coerce(X, Y) else null;
}

/// Returns the constant `name` of the custom numeric type `T`. Either the
/// declared value, or `from(default)` if `default` is not `null`. Stops
/// compilation otherwise.
///
/// ## Arguments
/// * `T` (`comptime type`): The custom numeric type.
/// * `name` (`comptime []const u8`): The constant (`"pi"`, `"e"`, ...).
/// * `default` (`comptime ?comptime_float`): The value to convert when none is
///   declared, or `null` if there is none.
///
/// ## Returns
/// `T`: The constant.
pub fn constant(comptime T: type, comptime name: []const u8, comptime default: ?comptime_float) T {
    comptime if (@field(declared(T), name) != null)
        return @field(declared(T), name).?;

    comptime if (default != null) {
        if (declared(T).integral)
            @compileError("zsl.numeric." ++ name ++ ": not defined for the integral type `" ++ @typeName(T) ++ "`.\n");

        return declared(T).from(default.?);
    };

    comptime reportMissing("zsl.numeric." ++ name, T, name, "");
}
