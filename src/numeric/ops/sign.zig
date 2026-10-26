const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Sign(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Sign: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => return X,
        .custom => {
            if (comptime !meta.hasMethod(X, "Sign", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Sign: " ++ @typeName(X) ++ " must implement `fn Sign(type) type`");

            return X.Sign(X);
        },
    }
}

/// Returns the sign of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.sign(x: X) numeric.Sign(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the sign of.
///
/// ## Returns
/// `numeric.Sign(@TypeOf(x))`: The sign of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Sign` method. The expected signature and
/// behavior of `Sign` are as follows:
/// * `fn Sign(type) type`: Returns the type of the sign of `x`.
///
/// `numeric.Sign(X)` or `X` must implement the required `sign` method. The
/// expected signature and behavior of `sign` are as follows:
/// * `fn sign(X) numeric.Sign(X)`: Returns the sign of `x`.
pub fn sign(x: anytype) numeric.Sign(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Sign(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => if (comptime @typeInfo(X).int.signedness == .unsigned)
            return if (x == 0) 0 else 1
        else
            return if (x > 0) 1 else if (x < 0) -1 else 0,
        .float => return if (x > 0.0) 1.0 else if (x < 0.0) -1.0 else x,
        .dyadic => return if (numeric.isZero(x) or numeric.isNan(x)) x else if (x.positive) numeric.cast(X, 1) else numeric.cast(X, -1),
        .complex => return if (numeric.isZero(x)) x else numeric.div(x, numeric.abs(x)),
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "sign",
                fn (X) numeric.Sign(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.sign: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn sign(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.sign(x);
        },
    }
}

/// Performs computation of the sign of `x` of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.signInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the sign of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `signInto` method. The expected
/// signature and behavior of `signInto` are as follows:
/// * `fn signInto(*O, X) void`: Computes the sign of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `signInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.sign`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn signInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.signInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "signInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.signInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "signInto", fn (*O, X) void, &.{ *O, X }))
                return O.signInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "signInto", fn (*O, X) void, &.{ *O, X }))
            return X.signInto(o, x);
    }

    return numeric.set(o, numeric.sign(x));
}
