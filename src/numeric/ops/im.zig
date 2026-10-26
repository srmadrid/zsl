const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Im(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Im: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => return meta.Scalar(X),
        .custom => {
            if (comptime !meta.hasMethod(X, "Im", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Im: " ++ @typeName(X) ++ " must implement `fn Im(type) type`");

            return X.Im(X);
        },
    }
}

/// Returns the imaginary part of a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.im(x: X) numeric.Im(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the imaginary part of.
///
/// ## Returns
/// `numeric.Im(@TypeOf(x))`: The imaginary part of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Im` method. The expected signature and
/// behavior of `Im` are as follows:
/// * `fn Im(type) type`: Returns the type of the imaginary part of `x`.
///
/// `numeric.Im(X)` or `X` must implement the required `im` method. The
/// expected signature and behavior of `im` are as follows:
/// * `fn im(X) numeric.Im(X)`: Returns the imaginary part of `x`.
pub fn im(x: anytype) numeric.Im(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Im(X);

    switch (comptime meta.numericType(X)) {
        .bool => return false,
        .int => return 0,
        .float => return 0.0,
        .dyadic => return numeric.cast(X, 0),
        .complex => return x.im,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "im",
                fn (X) numeric.Im(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.im: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn im(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.im(x);
        },
    }
}

/// Performs computation of the imaginary part of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.imInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the imaginary part of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `imInto` method. The expected
/// signature and behavior of `imInto` are as follows:
/// * `fn imInto(*O, X) void`: Computes the imaginary part of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `imInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.im`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn imInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.imInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "imInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.imInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "imInto", fn (*O, X) void, &.{ *O, X }))
                return O.imInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "imInto", fn (*O, X) void, &.{ *O, X }))
            return X.imInto(o, x);
    }

    return numeric.set(o, numeric.im(x));
}
