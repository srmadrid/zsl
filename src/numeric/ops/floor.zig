const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Floor(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Floor: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => return X,
        .int => return X,
        .float => return X,
        .dyadic => return X,
        .complex => @compileError("zsl.numeric.Floor: not defined for " ++ @typeName(X) ++ "."),
        .custom => {
            if (comptime !meta.hasMethod(X, "Floor", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Floor: " ++ @typeName(X) ++ " must implement `fn Floor(type) type`");

            return X.Floor(X);
        },
    }
}

/// Returns the floor `⌊x⌋` (the largest integral value not greater than `x`) of
/// a numeric `x`.
///
/// ## Signature
/// ```zig
/// numeric.floor(x: X) numeric.Floor(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the floor of.
///
/// ## Returns
/// `numeric.Floor(@TypeOf(x))`: The floor of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Floor` method. The expected signature and
/// behavior of `Floor` are as follows:
/// * `fn Floor(type) type`: Returns the type of the floor of `x`.
///
/// `numeric.Floor(X)` or `X` must implement the required `floor` method. The
/// expected signature and behavior of `floor` are as follows:
/// * `fn floor(X) numeric.Floor(X)`: Returns the floor of `x`.
pub fn floor(x: anytype) numeric.Floor(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Floor(X);

    switch (comptime meta.numericType(X)) {
        .bool => return x,
        .int => return x,
        .float => return @floor(x),
        .dyadic => return @import("round/dyadic.zig").round(x, .floor),
        .complex => unreachable,
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "floor",
                fn (X) numeric.Floor(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.floor: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn floor(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.floor(x);
        },
    }
}

/// Performs computation of the floor `⌊x⌋` (the largest integral value not
/// greater than `x`) of a numeric `x` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.floorInto(o: *O, x: X) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The numeric value to get the floor of.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O` or `X` should implement the required `floorInto` method. The expected
/// signature and behavior of `floorInto` are as follows:
/// * `fn floorInto(*O, X) void`: Computes the floor of `x` and stores it in `o`.
///
/// If neither `O` nor `X` implement the required `floorInto` method, the function
/// will fall back to using `numeric.set` with the result of `numeric.floor`,
/// potentially resulting in a less efficient implementation. In this case, `O`
/// and `X` must adhere to the requirements of these functions.
pub fn floorInto(o: anytype, x: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X))
        @compileError("zsl.numeric.floorInto: o must be a mutable one-item pointer to a numeric, and x must be a numeric, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) { // O and X both custom
            if (comptime meta.anyHasMethod(&.{ O, X }, "floorInto", fn (*O, X) void, &.{ *O, X })) |Impl|
                return Impl.floorInto(o, x);
        } else { // only O custom
            if (comptime meta.hasMethod(O, "floorInto", fn (*O, X) void, &.{ *O, X }))
                return O.floorInto(o, x);
        }
    } else if (comptime meta.isCustomNumeric(X)) { // only X custom
        if (comptime meta.hasMethod(X, "floorInto", fn (*O, X) void, &.{ *O, X }))
            return X.floorInto(o, x);
    }

    return numeric.set(o, numeric.floor(x));
}
