const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Trunc(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Trunc: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => @compileError("zsl.numeric.Trunc: not defined for " ++ @typeName(X) ++ "."),
        .custom => {
            if (comptime !meta.hasMethod(X, "Trunc", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Trunc: " ++ @typeName(X) ++ " must implement `fn Trunc(type) type`");

            return X.Trunc(X);
        },
    }
}

/// Returns the integral part of `x` (rounding towards zero) of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.trunc(x: X) numeric.Trunc(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the integral part of.
///
/// ## Returns
/// `numeric.Trunc(@TypeOf(x))`: The integral part of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Trunc` method. The expected signature and
/// behavior of `Trunc` are as follows:
/// * `fn Trunc(type) type`: Returns the type of the integral part of `x`.
///
/// `numeric.Trunc(X)` or `X` must implement the required `trunc` method. The
/// expected signature and behavior of `trunc` are as follows:
/// * `fn trunc(X) numeric.Trunc(X)`: Returns the integral part of `x`.
pub fn trunc(x: anytype) numeric.Trunc(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Trunc(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => return x,
        .float => return @trunc(x),
        .dyadic => return @import("round/dyadic.zig").round(x, .trunc),
        .complex => unreachable,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "trunc",
                fn (X) numeric.Trunc(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.trunc: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn trunc(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.trunc(x);
        },
    }
}

/// Performs computation of the integral part of `x` (rounding towards zero) of
/// a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.truncInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the integral part of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `truncInto` method. The expected
/// signature and behavior of `truncInto` are as follows:
/// * `fn truncInto(*O, X) void`: Computes the integral part of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `truncInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.trunc`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn truncInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.truncInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "truncInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.truncInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "truncInto", fn (*O, X) void, &.{ *O, X }))
                return O.truncInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "truncInto", fn (*O, X) void, &.{ *O, X }))
            return X.truncInto(o, x);
    }

    return numeric.set(o, numeric.trunc(x));
}
