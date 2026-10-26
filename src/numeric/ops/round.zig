const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Round(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Round: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => @compileError("zsl.numeric.Round: not defined for " ++ @typeName(X) ++ "."),
        .custom => {
            if (comptime !meta.hasMethod(X, "Round", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Round: " ++ @typeName(X) ++ " must implement `fn Round(type) type`");

            return X.Round(X);
        },
    }
}

/// Returns the nearest integral value to `x`, with halfway cases rounded away
/// from zero, of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.round(x: X) numeric.Round(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the rounded value of.
///
/// ## Returns
/// `numeric.Round(@TypeOf(x))`: The rounded value of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Round` method. The expected signature and
/// behavior of `Round` are as follows:
/// * `fn Round(type) type`: Returns the type of the rounded value of `x`.
///
/// `numeric.Round(X)` or `X` must implement the required `round` method. The
/// expected signature and behavior of `round` are as follows:
/// * `fn round(X) numeric.Round(X)`: Returns the rounded value of `x`.
pub fn round(x: anytype) numeric.Round(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Round(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => return x,
        .float => return @round(x),
        .dyadic => return @import("round/dyadic.zig").round(x, .round),
        .complex => unreachable,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "round",
                fn (X) numeric.Round(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.round: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn round(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.round(x);
        },
    }
}

/// Performs computation of the nearest integral value to `x`, with halfway
/// cases rounded away from zero, of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.roundInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the rounded value of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `roundInto` method. The expected
/// signature and behavior of `roundInto` are as follows:
/// * `fn roundInto(*O, X) void`: Computes the rounded value of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `roundInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.round`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn roundInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.roundInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "roundInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.roundInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "roundInto", fn (*O, X) void, &.{ *O, X }))
                return O.roundInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "roundInto", fn (*O, X) void, &.{ *O, X }))
            return X.roundInto(o, x);
    }

    return numeric.set(o, numeric.round(x));
}
