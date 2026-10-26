const meta = @import("../../meta.zig");

const numeric = @import("../../numeric.zig");

pub fn Arg(X: type) type {
    comptime if (!meta.isNumeric(X))
        @compileError("zsl.numeric.Arg: X must be a numeric type, got \n\tX = " ++ @typeName(X) ++ "\n");

    switch (comptime meta.numericType(X)) {
        .bool => @compileError("zsl.numeric.Arg: not defined for " ++ @typeName(X) ++ "."),
        .int => @compileError("zsl.numeric.Arg: not defined for " ++ @typeName(X) ++ "."),
        .float => return X,
        .dyadic => return X,
        .complex => return meta.Scalar(X),
        .custom => {
            if (comptime !meta.hasMethod(X, "Arg", fn (type) type, &.{X}))
                @compileError("zsl.numeric.Arg: " ++ @typeName(X) ++ " must implement `fn Arg(type) type`");

            return X.Arg(X);
        },
    }
}

/// Returns the argument (phase angle) `arg(x)` of a numeric `x`, in the
/// interval `[-π, π]`. For real `x`, the argument is `0` if `x` is positive
/// (or `+0`) and `π` if `x` is negative (or `-0`).
///
/// ## Signature
/// ```zig
/// numeric.arg(x: X) numeric.Arg(X)
/// ```
///
/// ## Arguments
/// * `x` (`anytype`): The numeric value to get the argument of.
///
/// ## Returns
/// `numeric.Arg(@TypeOf(x))`: The argument of `x`.
///
/// ## Custom type support
/// This function supports custom numeric types via specific method
/// implementations.
///
/// `X` must implement the required `Arg` method. The expected signature and
/// behavior of `Arg` are as follows:
/// * `fn Arg(type) type`: Returns the type of the argument of `x`.
///
/// `numeric.Arg(X)` or `X` must implement the required `arg` method. The
/// expected signature and behavior of `arg` are as follows:
/// * `fn arg(X) numeric.Arg(X)`: Returns the argument of `x`.
pub fn arg(x: anytype) numeric.Arg(@TypeOf(x)) {
    const X: type = @TypeOf(x);
    const R: type = numeric.Arg(X);

    switch (comptime meta.numericType(X)) {
        .bool => unreachable,
        .int => unreachable,
        .float => return numeric.atan2(@as(X, 0), x),
        .dyadic => return if (numeric.isNan(x)) x else if (x.positive) numeric.cast(X, 0) else numeric.pi(X),
        .complex => return numeric.atan2(numeric.im(x), numeric.re(x)),
        .custom => {
            const Impl: type = comptime meta.anyHasMethod(
                &.{ R, X },
                "arg",
                fn (X) numeric.Arg(X),
                &.{X},
            ) orelse
                @compileError("zsl.numeric.arg: " ++ @typeName(R) ++ " or " ++ @typeName(X) ++ " must implement `fn arg(" ++ @typeName(X) ++ ") " ++ @typeName(R) ++ "`");

            return Impl.arg(x);
        },
    }
}
