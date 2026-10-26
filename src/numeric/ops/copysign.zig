const std = @import("std");

const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Copysign(X: type, Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y))
        @compileError("zsl.numeric.Copysign: X and Y must be numeric types, got \n\tX = " ++ @typeName(X) ++ "\n\tY = " ++ @typeName(Y) ++ "\n");

    if (comptime meta.isCustomNumeric(X)) {
        if (comptime meta.isCustomNumeric(Y)) { // X and Y both custom
            const Impl: type = comptime meta.anyHasMethod(
                &.{ X, Y },
                "Copysign",
                fn (type, type) type,
                &.{ X, Y },
            ) orelse
                @compileError("zsl.numeric.Copysign: " ++ @typeName(X) ++ " or " ++ @typeName(Y) ++ " must implement `fn Copysign(type, type) type`");

            return Impl.Copysign(X, Y);
        } else { // only X custom
            comptime if (!meta.hasMethod(X, "Copysign", fn (type, type) type, &.{ X, Y }))
                @compileError("zsl.numeric.Copysign: " ++ @typeName(X) ++ " must implement `fn Copysign(type, type) type`");

            return X.Copysign(X, Y);
        }
    } else if (comptime meta.isCustomNumeric(Y)) { // only Y custom
        comptime if (!meta.hasMethod(Y, "Copysign", fn (type, type) type, &.{ X, Y }))
            @compileError("zsl.numeric.Copysign: " ++ @typeName(Y) ++ " must implement `fn Copysign(type, type) type`");

        return Y.Copysign(X, Y);
    }

    switch (comptime meta.numericType(X)) {
        .bool, .complex => @compileError("zsl.numeric.Copysign: not defined for " ++ @typeName(X) ++ " and " ++ @typeName(Y) ++ "."),
        .int, .float, .dyadic => switch (comptime meta.numericType(Y)) {
            .bool, .int, .float, .dyadic => {
                const R: type = numeric.Coerce(X, Y);

                if (comptime meta.numericType(R) == .int and meta.isUnsigned(R) and
                    meta.numericType(Y) != .bool and !meta.isUnsigned(Y))
                    @compileError("zsl.numeric.Copysign: the result type " ++ @typeName(R) ++ " is unsigned, so y must be a bool or an unsigned type, got \n\tX = " ++ @typeName(X) ++ "\n\tY = " ++ @typeName(Y) ++ "\n");

                return R;
            },
            .complex => @compileError("zsl.numeric.Copysign: not defined for " ++ @typeName(X) ++ " and " ++ @typeName(Y) ++ "."),
            .custom => unreachable,
        },
        .custom => unreachable,
    }
}

/// Returns a value with the magnitude of `x` and the sign of `y`. For floats,
/// the sign bit is used, so `-0.0` and negative NaNs count as negative. Bools
/// count as positive.
///
/// ## Signature
/// ```zig
/// numeric.copysign(x: X, y: Y) numeric.Copysign(X, Y)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The operand providing the magnitude.
/// * `y` (`anytype`): The operand providing the sign.
///
/// ## Returns
/// `numeric.Copysign(@TypeOf(x), @TypeOf(y))`: `|x|` with the sign of `y`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` or `Y` must implement the required `Copysign` method. The expected
/// signature and behavior of `Copysign` are as follows:
/// * `fn Copysign(type, type) type`: Returns the type of the result.
///
/// `numeric.Copysign(X, Y)`, `X` or `Y` must implement the required `copysign`
/// method. The expected signatures and behavior of `copysign` are as follows:
/// * `fn copysign(X, Y) numeric.Copysign(X, Y)`: Returns `|x|` with the sign of
///   `y`.
pub fn copysign(x: anytype, y: anytype) numeric.Copysign(@TypeOf(x), @TypeOf(y)) {
    const X: type = @TypeOf(x);
    const Y: type = @TypeOf(y);
    const R: type = numeric.Copysign(X, Y);

    if (comptime meta.isCustomNumeric(X)) {
        if (comptime meta.isCustomNumeric(Y)) { // X and Y both custom
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X, Y },
                "copysign",
                fn (X, Y) R,
                &.{ X, Y },
            ) orelse
                @compileError("zsl.numeric.copysign: " ++ @typeName(R) ++ ", " ++ @typeName(X) ++ " or " ++ @typeName(Y) ++ " must implement `fn copysign(" ++ @typeName(X) ++ ", " ++ @typeName(Y) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.copysign(x, y);
        } else { // only X custom
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "copysign",
                fn (X, Y) R,
                &.{ X, Y },
            ) orelse
                @compileError("zsl.numeric.copysign: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn copysign(" ++ @typeName(X) ++ ", " ++ @typeName(Y) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.copysign(x, y);
        }
    } else if (comptime meta.isCustomNumeric(Y)) { // only Y custom
        const Impl: type = comptime meta.anyHasMethod(
            &.{ R, Y },
            "copysign",
            fn (X, Y) R,
            &.{ X, Y },
        ) orelse
            @compileError("zsl.numeric.copysign: " ++ @typeName(R) ++ " or " ++ @typeName(Y) ++ " must implement `fn copysign(" ++ @typeName(X) ++ ", " ++ @typeName(Y) ++ ") " ++ @typeName(R) ++ "`");

        return Impl.copysign(x, y);
    }

    const negative: bool = switch (comptime meta.numericType(Y)) {
        .bool => false,
        .int => y < 0,
        .float => std.math.signbit(y),
        .dyadic => !y.positive,
        .complex, .custom => unreachable,
    };

    switch (comptime meta.numericType(R)) {
        .int => {
            const magnitude = numeric.cast(R, numeric.abs(x));
            return if (negative) -magnitude else magnitude;
        },
        .float => return std.math.copysign(numeric.cast(R, x), if (negative) @as(R, -1) else @as(R, 1)),
        .dyadic => {
            var r = numeric.cast(R, x);
            r.positive = !negative;
            return r;
        },
        else => unreachable,
    }
}

/// Performs computation of `|x|` with the sign of `y` into a numeric `o`.
///
/// ## Signature
/// ```zig
/// numeric.copysignInto(o: *O, x: X, y: Y) void
/// ```
///
/// ## Arguments
/// * `o` (`anytype`): The output operand.
/// * `x` (`anytype`): The operand providing the magnitude.
/// * `y` (`anytype`): The operand providing the sign.
///
/// ## Returns
/// `void`
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `O`, `X` or `Y` should implement the required `copysignInto` method. The
/// expected signature and behavior of `copysignInto` are as follows:
/// * `fn copysignInto(*O, X, Y) void`: Computes `|x|` with the sign of `y` and
///   stores it in `o`.
///
/// If none of `O`, `X` and `Y` implement the required `copysignInto` method,
/// the function will fall back to using `numeric.set` with the result of
/// `numeric.copysign`, potentially resulting in a less efficient
/// implementation. In this case, `O`, `X` and `Y` must adhere to the
/// requirements of these functions.
pub fn copysignInto(o: anytype, x: anytype, y: anytype) void {
    comptime var O: type = @TypeOf(o);
    const X: type = @TypeOf(x);
    const Y: type = @TypeOf(y);

    comptime if (!meta.isPointer(O) or meta.isConstPointer(O) or
        !meta.isNumeric(meta.Child(O)) or
        !meta.isNumeric(X) or
        !meta.isNumeric(Y))
        @compileError("zsl.numeric.copysignInto: o must be a mutable one-item pointer to a numeric, and x and y must be numerics, got \n\to: " ++ @typeName(O) ++ "\n\tx: " ++ @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    O = meta.Child(O);

    if (comptime meta.isCustomNumeric(O)) {
        if (comptime meta.isCustomNumeric(X)) {
            if (comptime meta.isCustomNumeric(Y)) { // O, X and Y all custom
                if (comptime meta.anyHasMethod(&.{ O, X, Y }, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y })) |Impl|
                    return Impl.copysignInto(o, x, y);
            } else { // only O and X custom
                if (comptime meta.anyHasMethod(&.{ O, X }, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y })) |Impl|
                    return Impl.copysignInto(o, x, y);
            }
        } else {
            if (comptime meta.isCustomNumeric(Y)) { // only O and Y custom
                if (comptime meta.anyHasMethod(&.{ O, Y }, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y })) |Impl|
                    return Impl.copysignInto(o, x, y);
            } else { // only O custom
                if (comptime meta.hasMethod(O, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y }))
                    return O.copysignInto(o, x, y);
            }
        }
    } else {
        if (comptime meta.isCustomNumeric(X)) {
            if (comptime meta.isCustomNumeric(Y)) { // only X and Y custom
                if (comptime meta.anyHasMethod(&.{ X, Y }, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y })) |Impl|
                    return Impl.copysignInto(o, x, y);
            } else { // only X custom
                if (comptime meta.hasMethod(X, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y }))
                    return X.copysignInto(o, x, y);
            }
        } else if (comptime meta.isCustomNumeric(Y)) { // only Y custom
            if (comptime meta.hasMethod(Y, "copysignInto", fn (*O, X, Y) void, &.{ *O, X, Y }))
                return Y.copysignInto(o, x, y);
        }
    }

    return numeric.set(o, numeric.copysign(x, y));
}
