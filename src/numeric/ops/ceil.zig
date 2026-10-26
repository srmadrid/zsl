const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Ceil(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Ceil: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => @compileError("zsl.numeric.Ceil: not defined for " ++ @typeName(X) ++ "."),
        .custom => {
            if (comptime !meta.hasMethod(X, "Ceil", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Ceil: " ++ @typeName(X) ++ " must implement `fn Ceil(type) type`");

            return X.Ceil(X);
        },
    }
}

/// Returns the ceiling `⌈x⌉` (the smallest integral value not less than `x`) of
/// a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.ceil(x: X) numeric.Ceil(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the ceiling of.
///
/// ## Returns
/// `numeric.Ceil(@TypeOf(x))`: The ceiling of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Ceil` method. The expected signature and
/// behavior of `Ceil` are as follows:
/// * `fn Ceil(type) type`: Returns the type of the ceiling of `x`.
///
/// `numeric.Ceil(X)` or `X` must implement the required `ceil` method. The
/// expected signature and behavior of `ceil` are as follows:
/// * `fn ceil(X) numeric.Ceil(X)`: Returns the ceiling of `x`.
pub fn ceil(x: anytype) numeric.Ceil(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Ceil(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => return x,
        .float => return @ceil(x),
        .dyadic => return @import("round/dyadic.zig").round(x, .ceil),
        .complex => unreachable,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "ceil",
                fn (X) numeric.Ceil(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.ceil: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn ceil(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.ceil(x);
        },
    }
}

/// Performs computation of the ceiling `⌈x⌉` (the smallest integral value not
/// less than `x`) of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.ceilInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the ceiling of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `ceilInto` method. The expected
/// signature and behavior of `ceilInto` are as follows:
/// * `fn ceilInto(*O, X) void`: Computes the ceiling of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `ceilInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.ceil`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn ceilInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.ceilInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "ceilInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.ceilInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "ceilInto", fn (*O, X) void, &.{ *O, X }))
                return O.ceilInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "ceilInto", fn (*O, X) void, &.{ *O, X }))
            return X.ceilInto(o, x);
    }

    return numeric.set(o, numeric.ceil(x));
}
