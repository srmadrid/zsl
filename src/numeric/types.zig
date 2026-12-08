const std = @import("std");

const meta = @import("../meta.zig");

const numeric = @import("../numeric.zig");

/// The kinds of numeric types zsl supports.
///
/// ## Values
/// * `bool`: `bool`.
/// * `int`: `u8`, `i64`, `u7`, `usize`, ..., and `comptime_int`.
/// * `float`: `f16`, `f32`, `f64`, `f80`, `f128`, and `comptime_float`.
/// * `dyadic`: `numeric.Dyadic(...)`, extended precision floats.
/// * `complex`: `numeric.Complex(...)`, over any real, non-integral scalar
///   type.
/// * `custom`: real scalar types implementing the numeric contract
///   (`pub const zsl_numeric: numeric.Scalar(T) = ...`).
///
/// The values are listed in promotion order, so that mixing two kinds gives the
/// later one (see `numeric.Coerce`).
pub const Kind = enum {
    bool,
    int,
    float,
    dyadic,
    complex,
    custom,
};

/// The descriptor of zsl's own numeric struct types (`Dyadic`, and `Complex`;
/// see `meta/descriptor.zig`).
pub const Descriptor = struct {
    /// `.dyadic` or `.complex`.
    kind: Kind,
};

/// The descriptor of `T`, or `null` if `T` is not one of zsl's numeric struct
/// types.
///
/// ## Arguments
/// * `T` (`comptime type`): The type.
///
/// ## Returns
/// `?numeric.Descriptor`: The descriptor of `T`, or `null` if `T` is not one of
/// zsl's numeric struct types.
pub fn descriptorOf(comptime T: type) ?numeric.Descriptor {
    return comptime meta.descriptor.get(T, Descriptor);
}

/// Returns `true` if `T` is a numeric type.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a numeric type.
pub fn isNumeric(comptime T: type) bool {
    return comptime switch (@typeInfo(T)) {
        .bool => true,
        .int, .comptime_int => true,
        .float, .comptime_float => true,
        .@"struct", .@"union" => numeric.contract.implements(T) or descriptorOf(T) != null,
        else => false,
    };
}

/// Returns the kind of the numeric type `N`. Stops compilation if `N` is not
/// numeric.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `Kind`: The kind of the numeric type `N`.
pub fn kindOf(comptime N: type) Kind {
    return comptime blk: {
        @setEvalBranchQuota(10_000);

        switch (@typeInfo(N)) {
            .bool => break :blk .bool,
            .int, .comptime_int => break :blk .int,
            .float, .comptime_float => break :blk .float,
            .@"struct", .@"union" => {
                if (numeric.contract.implements(N)) {
                    _ = numeric.contract.Declared(N); // validate the declaration
                    break :blk .custom;
                }

                if (descriptorOf(N)) |d|
                    break :blk d.kind;

                @compileError("zsl.numeric.kindOf: N must be a numeric type, got\n\tN = " ++ @typeName(N) ++ "\n" ++
                    "To use it as one, declare `pub const zsl_numeric: zsl.numeric.Scalar(" ++ @typeName(N) ++ ") = .{ ... };` (see `zsl.numeric.contract`).\n");
            },
            else => @compileError("zsl.numeric.kindOf: N must be a numeric type, got\n\tN = " ++ @typeName(N) ++ "\n"),
        }
    };
}

/// Returns `true` if `T` is a custom numeric type, that is, one implementing
/// the numeric contract (`numeric.kindOf(T) == .custom`).
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a custom numeric type, `false` otherwise.
pub fn isCustom(comptime T: type) bool {
    return comptime numeric.contract.implements(T);
}

/// Stops compilation, with the message of `zsl.numeric.<api>`, unless `N` is a
/// numeric type.
fn requireNumeric(comptime api: []const u8, comptime N: type) void {
    comptime if (!numeric.isNumeric(N))
        @compileError("zsl.numeric." ++ api ++ ": N must be a numeric type, got\n\tN = " ++ @typeName(N) ++ "\n");
}

/// Returns `true` if the values of the numeric type `N` are integers: `bool`,
/// integer types, and custom types declaring `integral = true`.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `bool`: `true` if the values of the numeric type `N` are integers.
pub fn isIntegral(comptime N: type) bool {
    comptime requireNumeric("isIntegral", N);

    return comptime switch (numeric.kindOf(N)) {
        .bool, .int => true,
        .float, .dyadic, .complex => false,
        .custom => numeric.contract.declared(N).integral,
    };
}

/// Returns `true` if the numeric type `N` is complex, i.e., a
/// `numeric.Complex(...)` type.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `bool`: `true` if the numeric type `N` is complex, `false` otherwise.
pub fn isComplex(comptime N: type) bool {
    comptime requireNumeric("isComplex", N);

    return comptime numeric.kindOf(N) == .complex;
}

/// Returns `true` if the numeric type `N` is real (not complex).
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `bool`: `true` if the numeric type `N` is real (not complex), `false`
/// otherwise.
pub fn isReal(comptime N: type) bool {
    return comptime !numeric.isComplex(N);
}

/// Returns `true` if the numeric type `N` cannot represent negative values:
/// `bool`, unsigned integers, and custom types declaring `unsigned = true`.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `bool`: `true` if the numeric type `N` cannot represent negative values:
/// `bool`, unsigned integers, and custom types declaring `unsigned = true`,
/// `false` otherwise.
pub fn isUnsigned(comptime N: type) bool {
    comptime requireNumeric("isUnsigned", N);

    return comptime switch (numeric.kindOf(N)) {
        .bool => true,
        .int => switch (@typeInfo(N)) {
            .int => |info| info.signedness == .unsigned,
            else => false, // comptime_int
        },
        .float, .dyadic, .complex => false,
        .custom => numeric.contract.declared(N).unsigned,
    };
}

/// Returns `true` if the numeric type `N` can represent negative values.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `bool`: `true` if the numeric type `N` can represent negative values,
/// `false` otherwise.
pub fn isSigned(comptime N: type) bool {
    return comptime !isUnsigned(N);
}

/// Returns the type used to accumulate sums and products of many values of the
/// numeric type `N` without overflow or catastrophic precision loss. Integers
/// narrower than 64 bits widen to 64 bits, `bool` counts in `usize`, `f16`
/// accumulates in `f32`, and custom types use the `Accumulator` of their
/// contract (the default is the type itself).
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `type`: The accumulator type.
pub fn Accumulator(comptime N: type) type {
    comptime requireNumeric("Accumulator", N);

    return comptime switch (numeric.kindOf(N)) {
        .bool => usize,
        .int => switch (@typeInfo(N)) {
            .int => |info| if (info.bits < 64)
                (if (info.signedness == .signed) i64 else u64)
            else
                N,
            else => N, // comptime_int
        },
        .float => switch (@typeInfo(N)) {
            .float => |info| if (info.bits <= 16) f32 else N,
            else => N, // comptime_float
        },
        .dyadic => N.Accumulator,
        .complex => numeric.Complex(Accumulator(numeric.Re(N))),
        .custom => numeric.contract.declared(N).Accumulator,
    };
}

/// Suggests a SIMD vector length for operating on values of type `N`, or `null`
/// if `N` does not map to hardware vectors. For complex types the length
/// suggested for the underlying scalar is halved.
///
/// ## Arguments
/// * `N` (`comptime type`): The numeric type.
///
/// ## Returns
/// `?comptime_int`: The vector length, or `null`.
pub fn suggestVectorLength(comptime N: type) ?comptime_int {
    return comptime switch (@typeInfo(N)) {
        .bool, .int, .float => std.simd.suggestVectorLength(N),
        .comptime_int, .comptime_float => null,
        else => if (isNumeric(N) and numeric.kindOf(N) == .complex and numeric.kindOf(numeric.Re(N)) == .float)
            numeric.max(
                1,
                (std.simd.suggestVectorLength(numeric.Re(N)) orelse return null) / 2,
            )
        else
            null,
    };
}

/// Suggests an unrolling factor for loops operating on values of the types
/// `types` (a tuple of types): four SIMD vectors of the shortest length, but at
/// most 128 bytes of the largest, so that the unrolled iterations fill between
/// two and four vector registers per value; or 1 if any of them does not map to
/// hardware vectors.
///
/// ## Signature
/// ```zig
/// numeric.suggestUnroll(comptime types: anytype) comptime_int
/// ```
///
/// ## Arguments
/// * `types` (`comptime anytype`): A tuple of the types the loop operates on
///   (for example `.{ f64, numeric.cf64 }`).
///
/// ## Returns
/// `comptime_int`: The number of iterations to unroll.
pub fn suggestUnroll(comptime types: anytype) comptime_int {
    comptime var len: ?comptime_int = null;
    comptime var size: comptime_int = 1;
    inline for (types) |T| {
        const v = suggestVectorLength(T) orelse return 1;
        len = if (len) |l| numeric.min(l, v) else v;
        size = numeric.max(size, @sizeOf(T));
    }

    const l = len orelse return 1;
    return numeric.max(l, numeric.min(4 * l, 128 / size));
}

/// The standard integer types, used by `numeric.Coerce` to widen mixed
/// signed/unsigned operands to the next standard width.
pub const standard_integer_types: [10]type = .{
    u8, u16, u32, u64, u128,
    i8, i16, i32, i64, i128,
};
