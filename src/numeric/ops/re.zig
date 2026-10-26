const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Re(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Re: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => return meta.Scalar(X),
        .custom => {
            if (comptime !meta.hasMethod(X, "Re", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Re: " ++ @typeName(X) ++ " must implement `fn Re(type) type`");

            return X.Re(X);
        },
    }
}

/// Returns the real part of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.re(x: X) numeric.Re(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the real part of.
///
/// ## Returns
/// `numeric.Re(@TypeOf(x))`: The real part of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Re` method. The expected signature and
/// behavior of `Re` are as follows:
/// * `fn Re(type) type`: Returns the type of the real part of `x`.
///
/// `numeric.Re(X)` or `X` must implement the required `re` method. The
/// expected signature and behavior of `re` are as follows:
/// * `fn re(X) numeric.Re(X)`: Returns the real part of `x`.
pub fn re(x: anytype) numeric.Re(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Re(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => return x,
        .float => return x,
        .dyadic => return x,
        .complex => return x.re,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "re",
                fn (X) numeric.Re(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.re: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn re(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.re(x);
        },
    }
}

/// Performs computation of the real part of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.reInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the real part of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `reInto` method. The expected
/// signature and behavior of `reInto` are as follows:
/// * `fn reInto(*O, X) void`: Computes the real part of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `reInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.re`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn reInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.reInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "reInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.reInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "reInto", fn (*O, X) void, &.{ *O, X }))
                return O.reInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "reInto", fn (*O, X) void, &.{ *O, X }))
            return X.reInto(o, x);
    }

    return numeric.set(o, numeric.re(x));
}
