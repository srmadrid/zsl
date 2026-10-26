const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Erfinv(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Erfinv: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => @compileError("zsl.numeric.Erfinv: not defined for " ++ @typeName(X) ++ "."),
        .int => @compileError("zsl.numeric.Erfinv: not defined for " ++ @typeName(X) ++ "."),
        .float => return X,
        .dyadic => return X,
        .complex => @compileError("zsl.numeric.Erfinv: not defined for " ++ @typeName(X) ++ "."),
        .custom => {
            if (comptime !meta.hasMethod(X, "Erfinv", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Erfinv: " ++ @typeName(X) ++ " must implement `fn Erfinv(type) type`");

            return X.Erfinv(X);
        },
    }
}

/// Returns the inverse error function `erf⁻¹(x)` of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.erfinv(x: X) numeric.Erfinv(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the inverse error function of.
///
/// ## Returns
/// `numeric.Erfinv(@TypeOf(x))`: The inverse error function of `x`.
///
/// `numeric.erfinv(±1) = ±∞`, and the result is NaN for `|x| > 1`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Erfinv` method. The expected signature and
/// behavior of `Erfinv` are as follows:
/// * `fn Erfinv(type) type`: Returns the type of the inverse error function of `x`.
///
/// `numeric.Erfinv(X)` or `X` must implement the required `erfinv` method. The
/// expected signature and behavior of `erfinv` are as follows:
/// * `fn erfinv(X) numeric.Erfinv(X)`: Returns the inverse error function of `x`.
pub fn erfinv(x: anytype) numeric.Erfinv(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Erfinv(X);

    switch (comptime meta.numericType(X)) {
        .bool => unreachable,
        .int => unreachable,
        .float => return @import("erfinv/float.zig").erfinv(x),
        .dyadic => @compileError("zsl.numeric.erfinv: not implemented for " ++ @typeName(X) ++ " yet."),
        .complex => unreachable,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "erfinv",
                fn (X) numeric.Erfinv(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.erfinv: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn erfinv(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.erfinv(x);
        },
    }
}

/// Performs computation of the inverse error function `erf⁻¹(x)` of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.erfinvInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the inverse error function of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `erfinvInto` method. The expected
/// signature and behavior of `erfinvInto` are as follows:
/// * `fn erfinvInto(*O, X) void`: Computes the inverse error function of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `erfinvInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.erfinv`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn erfinvInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.erfinvInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "erfinvInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.erfinvInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "erfinvInto", fn (*O, X) void, &.{ *O, X }))
                return O.erfinvInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "erfinvInto", fn (*O, X) void, &.{ *O, X }))
            return X.erfinvInto(o, x);
    }

    return numeric.set(o, numeric.erfinv(x));
}
