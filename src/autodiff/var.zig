const meta = @import("../meta.zig");

const numeric = @import("../numeric.zig");

const autodiff = @import("../autodiff.zig");

const @"var" = @This();

pub fn isVar(comptime T: type) bool {
    return switch (comptime @typeInfo(T)) {
        .@"union" => blk: {
            comptime if (@hasField(T, "constant") and @hasField(T, "tracked")) {
                const Constant = @TypeOf(@field(@as(T, undefined), "constant"));
                var Tracked = @TypeOf(@field(@as(T, undefined), "tracked"));

                if (@typeInfo(Tracked) != .@"struct" or !@hasField(Tracked, "tape") or !@hasField(Tracked, "id") or
                    @FieldType(Tracked, "id") != usize)
                    break :blk false;

                Tracked = @FieldType(Tracked, "tape");

                if (!meta.isPointer(Tracked))
                    break :blk false;

                Tracked = meta.Child(Tracked);

                if (!@hasDecl(Tracked, "Numeric"))
                    break :blk false;

                Tracked = Tracked.Numeric;

                break :blk Constant == Tracked and meta.isNumeric(Constant);
            };

            break :blk false;
        },
        else => false,
    };
}

pub fn Var(N: type) type {
    if (comptime !meta.isNumeric(N))
        @compileError("zsl.autodiff.Var: N must be a numeric type, got \n\tN: " ++ @typeName(N) ++ "\n");

    return union(enum) {
        constant: N,
        tracked: struct {
            tape: *autodiff.Tape(N),
            id: usize,
        },

        // Type signature
        pub const is_numeric = true;
        pub const is_integral = meta.isIntegral(N);
        pub const is_complex = meta.isComplex(N);
        pub const is_unsigned = meta.isUnsigned(N);

        pub const Accumulator = autodiff.Var(meta.Accumulator(N));
        pub const Real = autodiff.Var(meta.Real(N));
        pub const Scalar = N;

        pub fn init(tape: *autodiff.Tape(N), value: N) autodiff.Var(N) {
            const id = tape.pushAssumeCapacity(.{
                .op = .@"var",
                .left = numeric.highest(usize),
                .right = numeric.highest(usize),
                .val = value,
            });

            return .{ .tracked = .{ .tape = tape, .id = id } };
        }

        // Basic operations
        pub const Abs = @"var".Abs;
        pub const abs = @"var".abs;
        pub const Abs1 = @"var".Abs1;
        pub const abs1 = @"var".abs1;
        pub const Abs2 = @"var".Abs2;
        pub const abs2 = @"var".abs2;
        pub const Neg = @"var".Neg;
        pub const neg = @"var".neg;
        pub const Re = @"var".Re;
        pub const re = @"var".re;
        pub const Im = @"var".Im;
        pub const im = @"var".im;
        pub const Conj = @"var".Conj;
        pub const conj = @"var".conj;
        pub const Sign = @"var".Sign;
        pub const sign = @"var".sign;

        // Arithmetic operations
        pub const Add = @"var".Add;
        pub const add = @"var".add;
        pub const Sub = @"var".Sub;
        pub const sub = @"var".sub;
        pub const Mul = @"var".Mul;
        pub const mul = @"var".mul;
        pub const Fma = @"var".Fma;
        pub const fma = @"var".fma;
        pub const Div = @"var".Div;
        pub const div = @"var".div;

        // Comparison operations
        // pub const cmp = ops.cmp;
        pub const eq = @"var".eq;
        pub const ne = @"var".ne;
        pub const lt = @"var".lt;
        pub const le = @"var".le;
        pub const gt = @"var".gt;
        pub const ge = @"var".ge;
        pub const Max = @"var".Max;
        pub const max = @"var".max;
        pub const Min = @"var".Min;
        pub const min = @"var".min;

        // Exponential functions
        pub const Exp = @"var".Exp;
        pub const exp = @"var".exp;
        pub const Ln = @"var".Ln;
        pub const ln = @"var".ln;

        // Power functions
        pub const Pow = @"var".Pow;
        pub const pow = @"var".pow;
        pub const Sqrt = @"var".Sqrt;
        pub const sqrt = @"var".sqrt;
        pub const Cbrt = @"var".Cbrt;
        pub const cbrt = @"var".cbrt;
        pub const Hypot = @"var".Hypot;
        pub const hypot = @"var".hypot;

        // Trigonometric functions
        pub const Sin = @"var".Sin;
        pub const sin = @"var".sin;
        pub const Cos = @"var".Cos;
        pub const cos = @"var".cos;
        pub const Tan = @"var".Tan;
        pub const tan = @"var".tan;
        pub const Asin = @"var".Asin;
        pub const asin = @"var".asin;
        pub const Acos = @"var".Acos;
        pub const acos = @"var".acos;
        pub const Atan = @"var".Atan;
        pub const atan = @"var".atan;
        pub const Atan2 = @"var".Atan2;
        pub const atan2 = @"var".atan2;

        // Hyperbolic functions
        pub const Sinh = @"var".Sinh;
        pub const sinh = @"var".sinh;
        pub const Cosh = @"var".Cosh;
        pub const cosh = @"var".cosh;
        pub const Tanh = @"var".Tanh;
        pub const tanh = @"var".tanh;
        pub const Asinh = @"var".Asinh;
        pub const asinh = @"var".asinh;
        pub const Acosh = @"var".Acosh;
        pub const acosh = @"var".acosh;
        pub const Atanh = @"var".Atanh;
        pub const atanh = @"var".atanh;

        pub fn backward(self: autodiff.Var(N)) void {
            switch (self) {
                .constant => return,
                .tracked => |t| {
                    t.tape.nodes[t.id].grad = numeric.cast(N, 1);

                    var i: usize = t.id + 1;
                    while (i > 0) {
                        i -= 1;
                        const node = &t.tape.nodes[i];
                        const g = node.grad;

                        if (numeric.eq(g, 0))
                            continue;

                        switch (node.op) {
                            .@"var" => {},
                            .abs => {
                                // `d/dx |x| = x / |x| = x / node.val` (`x != 0`).
                                if (!numeric.eq(node.val, 0)) {
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        numeric.div(numeric.mul(g, t.tape.nodes[node.left].val), node.val),
                                    );
                                }
                            },
                            .abs1 => {
                                // `d/dx abs1(x) = sign(x)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, numeric.sign(t.tape.nodes[node.left].val)),
                                );
                            },
                            .abs2 => {
                                // `d/dx |x|² = 2x`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, numeric.mul(2, t.tape.nodes[node.left].val)),
                                );
                            },
                            .neg => {
                                // `d/dx (-x) = -1`.
                                numeric.subInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    g,
                                );
                            },
                            .re => {
                                // `d/dx Re{x} = Re{g}`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.re(g),
                                );
                            },
                            .im => {
                                // `d/dx Im{x} = Im{g}`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.im(g),
                                );
                            },
                            .conj => {
                                // `d/dx x̅ = g̅`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.conj(g),
                                );
                            },
                            .sign => {
                                // `d/dx sign(x) = 0` (almost everywhere).
                            },
                            .add => {
                                // `d/dx (x + y) = 1`.
                                if (node.left != numeric.highest(usize))
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        g,
                                    );

                                // `d/dy (x + y) = 1`.
                                if (node.right != numeric.highest(usize))
                                    numeric.addInto(
                                        &t.tape.nodes[node.right].grad,
                                        t.tape.nodes[node.right].grad,
                                        g,
                                    );
                            },
                            .sub => {
                                // `d/dx (x - y) = 1`.
                                if (node.left != numeric.highest(usize))
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        g,
                                    );

                                // `d/dy (x - y) = -1`.
                                if (node.right != numeric.highest(usize))
                                    numeric.subInto(
                                        &t.tape.nodes[node.right].grad,
                                        t.tape.nodes[node.right].grad,
                                        g,
                                    );
                            },
                            .mul => {
                                // `d/dx (x * y) = y`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, t.tape.nodes[node.right].val),
                                );

                                // `d/dy (x * y) = x`.
                                numeric.addInto(
                                    &t.tape.nodes[node.right].grad,
                                    t.tape.nodes[node.right].grad,
                                    numeric.mul(g, t.tape.nodes[node.left].val),
                                );
                            },
                            .div => {
                                // `d/dx (x / y) = 1 / y`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        t.tape.nodes[node.right].val,
                                    ),
                                );

                                // `d/dy (x / y) = -x / y²`.
                                numeric.subInto(
                                    &t.tape.nodes[node.right].grad,
                                    t.tape.nodes[node.right].grad,
                                    numeric.div(
                                        numeric.mul(g, t.tape.nodes[node.left].val),
                                        numeric.mul(t.tape.nodes[node.right].val, t.tape.nodes[node.right].val),
                                    ),
                                );
                            },
                            .max => {
                                // `d/dx max(x, y) = if x > y  1  else  0`.
                                if (numeric.gt(t.tape.nodes[node.left].val, t.tape.nodes[node.right].val))
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        g,
                                    )
                                else // `d/dy max(x, y) = if y >= x  1  else  0`.
                                    numeric.addInto(
                                        &t.tape.nodes[node.right].grad,
                                        t.tape.nodes[node.right].grad,
                                        g,
                                    );
                            },
                            .min => {
                                // `d/dx min(x, y) = if x < y  1  else  0`.
                                if (numeric.lt(t.tape.nodes[node.left].val, t.tape.nodes[node.right].val))
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        g,
                                    )
                                else // `d/dy min(x, y) = if y <= x  1  else  0`.
                                    numeric.addInto(
                                        &t.tape.nodes[node.right].grad,
                                        t.tape.nodes[node.right].grad,
                                        g,
                                    );
                            },
                            .exp => {
                                // `d/dx exp(x) = exp(x) = node.val`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, node.val),
                                );
                            },
                            .ln => {
                                // `d/dx ln(x) = 1 / x`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(g, t.tape.nodes[node.left].val),
                                );
                            },
                            .pow => {
                                // `d/dx (x^y) = y * x^(y - 1) = (y * node.val) / x`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(
                                        g,
                                        numeric.div(
                                            numeric.mul(t.tape.nodes[node.right].val, node.val),
                                            t.tape.nodes[node.left].val,
                                        ),
                                    ),
                                );

                                // `d/dy (x^y) = x^y * ln(x) = node.val * ln(x)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.right].grad,
                                    t.tape.nodes[node.right].grad,
                                    numeric.mul(
                                        g,
                                        numeric.mul(
                                            node.val,
                                            numeric.ln(t.tape.nodes[node.left].val),
                                        ),
                                    ),
                                );
                            },
                            .sqrt => {
                                // `d/dx sqrt(x) = 1 / (2 * sqrt(x)) = 1 / (2 * node.val)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(g, numeric.mul(2, node.val)),
                                );
                            },
                            .cbrt => {
                                // `d/dx cbrt(x) = 1 / (3 * cbrt(x)²) = 1 / (3 * node.val²)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.mul(3, numeric.mul(node.val, node.val)),
                                    ),
                                );
                            },
                            .hypot => {
                                // `d/dx hypot(x, y) = x / hypot(x, y) = x / node.val`.
                                if (node.left != numeric.highest(usize))
                                    numeric.addInto(
                                        &t.tape.nodes[node.left].grad,
                                        t.tape.nodes[node.left].grad,
                                        numeric.div(
                                            numeric.mul(g, t.tape.nodes[node.left].val),
                                            node.val,
                                        ),
                                    );

                                // `d/dy hypot(x, y) = y / hypot(x, y) = y / node.val`.
                                if (node.right != numeric.highest(usize))
                                    numeric.addInto(
                                        &t.tape.nodes[node.right].grad,
                                        t.tape.nodes[node.right].grad,
                                        numeric.div(
                                            numeric.mul(g, t.tape.nodes[node.right].val),
                                            node.val,
                                        ),
                                    );
                            },
                            .sin => {
                                // `d/dx sin(x) = cos(x)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, numeric.cos(t.tape.nodes[node.left].val)),
                                );
                            },
                            .cos => {
                                // `d/dx cos(x) = -sin(x)`.
                                numeric.subInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, numeric.sin(t.tape.nodes[node.left].val)),
                                );
                            },
                            .tan => {
                                // `d/dx tan(x) = sec²(x) = 1 + tan²(x) = 1 + node.val²`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(g, numeric.add(1, numeric.mul(node.val, node.val))),
                                );
                            },
                            .asin => {
                                // `d/dx asin(x) = 1 / sqrt(1 - x²)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.sqrt(
                                            numeric.sub(
                                                1,
                                                numeric.mul(
                                                    t.tape.nodes[node.left].val,
                                                    t.tape.nodes[node.left].val,
                                                ),
                                            ),
                                        ),
                                    ),
                                );
                            },
                            .acos => {
                                // `d/dx acos(x) = -1 / sqrt(1 - x²)`.
                                numeric.subInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.sqrt(
                                            numeric.sub(
                                                1,
                                                numeric.mul(
                                                    t.tape.nodes[node.left].val,
                                                    t.tape.nodes[node.left].val,
                                                ),
                                            ),
                                        ),
                                    ),
                                );
                            },
                            .atan => {
                                // `d/dx atan(x) = 1 / (1 + x²)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.add(
                                            1,
                                            numeric.mul(
                                                t.tape.nodes[node.left].val,
                                                t.tape.nodes[node.left].val,
                                            ),
                                        ),
                                    ),
                                );
                            },
                            .atan2 => {
                                const denom = numeric.add(
                                    numeric.mul(
                                        t.tape.nodes[node.left].val,
                                        t.tape.nodes[node.left].val,
                                    ),
                                    numeric.mul(
                                        t.tape.nodes[node.right].val,
                                        t.tape.nodes[node.right].val,
                                    ),
                                );

                                // `d/dx atan2(x, y) = y / (x² + y²)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        numeric.mul(
                                            g,
                                            t.tape.nodes[node.right].val,
                                        ),
                                        denom,
                                    ),
                                );

                                // `d/dy atan2(x, y) = -x / (x² + y²)`.
                                numeric.subInto(
                                    &t.tape.nodes[node.right].grad,
                                    t.tape.nodes[node.right].grad,
                                    numeric.div(
                                        numeric.mul(
                                            g,
                                            t.tape.nodes[node.left].val,
                                        ),
                                        denom,
                                    ),
                                );
                            },
                            .sinh => {
                                // `d/dx sinh(x) = cosh(x)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(
                                        g,
                                        numeric.cosh(t.tape.nodes[node.left].val),
                                    ),
                                );
                            },
                            .cosh => {
                                // `d/dx cosh(x) = sinh(x)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(
                                        g,
                                        numeric.sinh(t.tape.nodes[node.left].val),
                                    ),
                                );
                            },
                            .tanh => {
                                // `d/dx tanh(x) = sech²(x) = 1 - tanh²(x) = 1 - node.val²`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.mul(
                                        g,
                                        numeric.sub(
                                            1,
                                            numeric.mul(node.val, node.val),
                                        ),
                                    ),
                                );
                            },
                            .asinh => {
                                // `d/dx asinh(x) = 1 / sqrt(x² + 1)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.sqrt(
                                            numeric.add(
                                                numeric.mul(
                                                    t.tape.nodes[node.left].val,
                                                    t.tape.nodes[node.left].val,
                                                ),
                                                1,
                                            ),
                                        ),
                                    ),
                                );
                            },
                            .acosh => {
                                // `d/dx acosh(x) = 1 / sqrt(x² - 1)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.sqrt(
                                            numeric.sub(
                                                numeric.mul(
                                                    t.tape.nodes[node.left].val,
                                                    t.tape.nodes[node.left].val,
                                                ),
                                                1,
                                            ),
                                        ),
                                    ),
                                );
                            },
                            .atanh => {
                                // `d/dx atanh(x) = 1 / (1 - x²)`.
                                numeric.addInto(
                                    &t.tape.nodes[node.left].grad,
                                    t.tape.nodes[node.left].grad,
                                    numeric.div(
                                        g,
                                        numeric.sub(
                                            1,
                                            numeric.mul(
                                                t.tape.nodes[node.left].val,
                                                t.tape.nodes[node.left].val,
                                            ),
                                        ),
                                    ),
                                );
                            },
                        }
                    }
                },
            }
        }

        pub fn getVal(self: autodiff.Var(N)) N {
            switch (self) {
                .constant => |c| return c,
                .tracked => |t| return t.tape.nodes[t.id].val,
            }
        }

        pub fn setVal(self: *autodiff.Var(N), val: N) void {
            switch (self.*) {
                .constant => self.constant = val,
                .tracked => |t| t.tape.nodes[t.id].val = val,
            }
        }

        pub fn getGrad(self: autodiff.Var(N)) N {
            switch (self) {
                .constant => return numeric.cast(N, 1),
                .tracked => |t| return t.tape.nodes[t.id].grad,
            }
        }

        pub fn setGrad(self: *autodiff.Var(N), grad: N) void {
            switch (self.*) {
                .constant => {},
                .tracked => |t| t.tape.nodes[t.id].grad = grad,
            }
        }

        pub fn fromInt(x: anytype) autodiff.Var(N) {
            return .{ .constant = numeric.cast(N, x) };
        }

        pub fn fromFloat(x: anytype) autodiff.Var(N) {
            return .{ .constant = numeric.cast(N, x) };
        }

        pub fn toFloat(self: autodiff.Var(N), comptime Float: type) Float {
            return numeric.cast(Float, self.getVal());
        }

        pub fn toComplex(self: autodiff.Var(N), comptime Complex: type) Complex {
            return numeric.cast(Complex, self.getVal());
        }
    };
}

fn Abs(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Abs: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn abs(x: anytype) Abs(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Abs(X) = .{ .constant = undefined };

            numeric.absInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .abs,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.absInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Abs1(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Abs1: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn abs1(x: anytype) Abs1(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Abs1(X) = .{ .constant = undefined };

            numeric.abs1Into(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .abs1,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.abs1Into(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Abs2(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Abs2: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn abs2(x: anytype) Abs2(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Abs2(X) = .{ .constant = undefined };

            numeric.abs2Into(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .abs2,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.abs2Into(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Neg(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Neg: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn neg(x: anytype) Neg(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Neg(X) = .{ .constant = undefined };

            numeric.negInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .neg,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.negInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Re(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Re: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn re(x: anytype) Re(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Re(X) = .{ .constant = undefined };

            numeric.reInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .re,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.reInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Im(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Im: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn im(x: anytype) Im(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Im(X) = .{ .constant = undefined };

            numeric.imInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .im,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.imInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Conj(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Conj: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn conj(x: anytype) Conj(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Conj(X) = .{ .constant = undefined };

            numeric.conjInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .conj,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.conjInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Sign(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Sign: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn sign(x: anytype) Sign(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Sign(X) = .{ .constant = undefined };

            numeric.signInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .sign,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.signInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Add(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Add: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Add: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn add(x: anytype, y: anytype) Add(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Add(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.addInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .add,
        .left = idOf(x),
        .right = idOf(y),
        .val = undefined,
    };

    numeric.addInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Sub(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Sub: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Sub: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn sub(x: anytype, y: anytype) Sub(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Sub(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.subInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .sub,
        .left = idOf(x),
        .right = idOf(y),
        .val = undefined,
    };

    numeric.subInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Mul(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Mul: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Mul: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn mul(x: anytype, y: anytype) Mul(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Mul(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.mulInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .mul,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.mulInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Fma(comptime X: type, comptime Y: type, comptime Z: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or !meta.isNumeric(Z) or (!isVar(X) and !isVar(Y) and !isVar(Z)))
        @compileError("zsl.autodiff.@\"var\".Fma: at least one of X, Y or Z must be a var type, the others must be numeric or var types, got\n\tX = " ++
            @typeName(X) ++ "\n\tY = " ++ @typeName(Y) ++ "\n\tZ = " ++ @typeName(Z) ++ "\n");

    switch (comptime isVar(X)) {
        true => switch (comptime isVar(Y)) {
            true => switch (comptime isVar(Z)) {
                true => if (comptime X != Y or X != Z)
                    @compileError("zsl.autodiff.@\"var\".Fma: if X, Y and Z are all var types, they must be equal, got\n\tX = " ++
                        @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n"),
                false => if (comptime X != Y)
                    @compileError("zsl.autodiff.@\"var\".Fma: if X and Y are all both types, they must be equal, got\n\tX = " ++
                        @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n"),
            },
            false => switch (comptime isVar(Z)) {
                true => if (comptime X != Z)
                    @compileError("zsl.autodiff.@\"var\".Fma: if X and Z are all both types, they must be equal, got\n\tX = " ++
                        @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n"),
                false => {},
            },
        },
        false => switch (comptime isVar(Y)) {
            true => switch (comptime isVar(Z)) {
                true => if (comptime Y != Z)
                    @compileError("zsl.autodiff.@\"var\".Fma: if Y and Z are all both types, they must be equal, got\n\tX = " ++
                        @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n"),
                false => {},
            },
            false => switch (comptime isVar(Z)) {
                true => {},
                false => unreachable,
            },
        },
    }

    return if (comptime isVar(X)) X else if (comptime isVar(Y)) Y else Z;
}

fn fma(x: anytype, y: anytype, z: anytype) Fma(@TypeOf(x), @TypeOf(y), @TypeOf(z)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const Z = @TypeOf(z);
    const R = Fma(X, Y, Z);

    const x_val = valOf(x);
    const y_val = valOf(y);
    const z_val = valOf(z);

    if (!isTracked(x) and !isTracked(y) and !isTracked(z)) {
        var result: R = .{ .constant = undefined };
        numeric.fmaInto(&result.constant, x_val, y_val, z_val);
        return result;
    }

    const tape = getTape3(x, y, z);

    const idx = ensureTracked(tape, x);
    const idy = ensureTracked(tape, y);
    const idz = ensureTracked(tape, z);

    var mul_val: meta.Scalar(R) = undefined;
    numeric.mulInto(&mul_val, x_val, y_val);

    const id_mul = tape.pushAssumeCapacity(.{
        .op = .mul,
        .left = idx,
        .right = idy,
        .val = mul_val,
    });

    var fma_val: meta.Scalar(R) = undefined;
    numeric.fmaInto(&fma_val, x_val, y_val, z_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(.{
                .op = .add,
                .left = id_mul,
                .right = idz,
                .val = fma_val,
            }),
        },
    };
}

fn Div(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Div: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Div: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn div(x: anytype, y: anytype) Div(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Div(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.divInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .div,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.divInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn eq(x: anytype, y: @TypeOf(x)) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".eq: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.eq(x.getVal(), y.getVal());
}

fn ne(x: anytype, y: anytype) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".ne: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.ne(x.getVal(), y.getVal());
}

fn lt(x: anytype, y: anytype) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".lt: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.lt(x.getVal(), y.getVal());
}

fn le(x: anytype, y: anytype) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".le: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.le(x.getVal(), y.getVal());
}

fn gt(x: anytype, y: anytype) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".gt: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.gt(x.getVal(), y.getVal());
}

fn ge(x: anytype, y: anytype) bool {
    const X: type = @TypeOf(x);

    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".ge: x and y must be vars, got\n\tx, y: " ++
            @typeName(X) ++ "\n");

    return numeric.ge(x.getVal(), y.getVal());
}

fn Max(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Max: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Max: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn max(x: anytype, y: anytype) Max(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Max(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.maxInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .max,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.maxInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Min(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Min: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Min: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn min(x: anytype, y: anytype) Min(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Min(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.minInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .min,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.minInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Exp(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Exp: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn exp(x: anytype) Exp(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Exp(X) = .{ .constant = undefined };

            numeric.expInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .exp,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.expInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Ln(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Ln: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn ln(x: anytype) Ln(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Ln(X) = .{ .constant = undefined };

            numeric.lnInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .ln,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.lnInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Pow(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Pow: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Pow: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn pow(x: anytype, y: anytype) Pow(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Pow(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.powInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .pow,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.powInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Sqrt(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Sqrt: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn sqrt(x: anytype) Sqrt(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Sqrt(X) = .{ .constant = undefined };

            numeric.sqrtInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .sqrt,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.sqrtInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Cbrt(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Cbrt: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn cbrt(x: anytype) Cbrt(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Cbrt(X) = .{ .constant = undefined };

            numeric.cbrtInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .cbrt,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.cbrtInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Hypot(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Hypot: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Hypot: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn hypot(x: anytype, y: anytype) Hypot(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Hypot(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.hypotInto(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .hypot,
        .left = idOf(x),
        .right = idOf(y),
        .val = undefined,
    };

    numeric.hypotInto(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Sin(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Sin: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn sin(x: anytype) Sin(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Sin(X) = .{ .constant = undefined };

            numeric.sinInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .sin,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.sinInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Cos(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Cos: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn cos(x: anytype) Cos(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Cos(X) = .{ .constant = undefined };

            numeric.cosInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .cos,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.cosInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Tan(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Tan: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn tan(x: anytype) Tan(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Tan(X) = .{ .constant = undefined };

            numeric.tanInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .tan,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.tanInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Asin(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Asin: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn asin(x: anytype) Asin(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Asin(X) = .{ .constant = undefined };

            numeric.asinInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .asin,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.asinInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Acos(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Acos: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn acos(x: anytype) Acos(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Acos(X) = .{ .constant = undefined };

            numeric.acosInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .acos,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.acosInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Atan(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Atan: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn atan(x: anytype) Atan(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Atan(X) = .{ .constant = undefined };

            numeric.atanInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .atan,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.atanInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Atan2(comptime X: type, comptime Y: type) type {
    comptime if (!meta.isNumeric(X) or !meta.isNumeric(Y) or (!isVar(X) and !isVar(Y)))
        @compileError("zsl.autodiff.@\"var\".Atan2: at least one of X or Y must be a var type, the other must be a numeric or a var type, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    comptime if (isVar(X) and isVar(Y) and X != Y)
        @compileError("zsl.autodiff.@\"var\".Atan2: if X and Y are both var types, they must be equal, got\n\tX = " ++
            @typeName(X) ++ "\n\ty: " ++ @typeName(Y) ++ "\n");

    return if (comptime isVar(X)) X else Y;
}

fn atan2(x: anytype, y: anytype) Atan2(@TypeOf(x), @TypeOf(y)) {
    const X = @TypeOf(x);
    const Y = @TypeOf(y);
    const R = Atan2(X, Y);

    const x_val = valOf(x);
    const y_val = valOf(y);

    if (!isTracked(x) and !isTracked(y)) {
        var result: R = .{ .constant = undefined };

        numeric.atan2Into(&result.constant, x_val, y_val);

        return result;
    }

    const tape = getTape2(x, y);
    var node: autodiff.Tape(meta.Scalar(R)).Node = .{
        .op = .atan2,
        .left = ensureTracked(tape, x),
        .right = ensureTracked(tape, y),
        .val = undefined,
    };

    numeric.atan2Into(&node.val, x_val, y_val);

    return .{
        .tracked = .{
            .tape = tape,
            .id = tape.pushAssumeCapacity(node),
        },
    };
}

fn Sinh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Sinh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn sinh(x: anytype) Sinh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Sinh(X) = .{ .constant = undefined };

            numeric.sinhInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .sinh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.sinhInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Cosh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Cosh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn cosh(x: anytype) Cosh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Cosh(X) = .{ .constant = undefined };

            numeric.coshInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .cosh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.coshInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Tanh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Tanh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn tanh(x: anytype) Tanh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Tanh(X) = .{ .constant = undefined };

            numeric.tanhInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .tanh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.tanhInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Asinh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Asinh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn asinh(x: anytype) Asinh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Asinh(X) = .{ .constant = undefined };

            numeric.asinhInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .asinh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.asinhInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Acosh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Acosh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn acosh(x: anytype) Acosh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Acosh(X) = .{ .constant = undefined };

            numeric.acoshInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .acosh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.acoshInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

fn Atanh(comptime X: type) type {
    comptime if (!meta.isNumeric(X) or !isVar(X))
        @compileError("zsl.autodiff.@\"var\".Atanh: X must be a var type, got\n\tX = " ++ @typeName(X) ++ "\n");

    return X;
}

fn atanh(x: anytype) Atanh(@TypeOf(x)) {
    const X: type = @TypeOf(x);

    switch (x) {
        .constant => |cx| {
            var result: Atanh(X) = .{ .constant = undefined };

            numeric.atanhInto(&result.constant, cx);

            return result;
        },
        .tracked => |tx| {
            var node: autodiff.Tape(meta.Scalar(X)).Node = .{
                .op = .atanh,
                .left = tx.id,
                .right = numeric.highest(usize),
                .val = undefined,
            };

            numeric.atanhInto(&node.val, x.getVal());

            return .{
                .tracked = .{
                    .tape = tx.tape,
                    .id = tx.tape.pushAssumeCapacity(node),
                },
            };
        },
    }
}

// Utils
inline fn valOf(x: anytype) if (isVar(@TypeOf(x))) meta.Scalar(@TypeOf(x)) else @TypeOf(x) {
    return if (comptime isVar(@TypeOf(x)))
        x.getVal()
    else
        x;
}

inline fn isTracked(x: anytype) bool {
    return if (comptime isVar(@TypeOf(x)))
        switch (x) {
            .constant => false,
            .tracked => true,
        }
    else
        false;
}

inline fn ensureTracked(tape: anytype, x: anytype) usize {
    return if (comptime isVar(@TypeOf(x)))
        switch (x) {
            .tracked => |t| t.id,
            .constant => |c| tape.pushAssumeCapacity(.{
                .op = .@"var",
                .left = numeric.highest(usize),
                .right = numeric.highest(usize),
                .val = c,
            }),
        }
    else
        tape.pushAssumeCapacity(.{
            .op = .@"var",
            .left = numeric.highest(usize),
            .right = numeric.highest(usize),
            .val = numeric.cast(meta.Child(@TypeOf(tape)).Numeric, x),
        });
}

inline fn getTape2(x: anytype, y: anytype) if (isVar(@TypeOf(x))) *autodiff.Tape(meta.Scalar(@TypeOf(x))) else *autodiff.Tape(meta.Scalar(@TypeOf(y))) {
    if (comptime isVar(@TypeOf(x))) {
        switch (x) {
            .tracked => |t| return t.tape,
            .constant => {},
        }
    }

    if (comptime isVar(@TypeOf(y))) {
        switch (y) {
            .tracked => |t| return t.tape,
            .constant => {},
        }
    }

    unreachable;
}

inline fn getTape3(x: anytype, y: anytype, z: anytype) if (isVar(@TypeOf(x))) *autodiff.Tape(meta.Scalar(@TypeOf(x))) else if (isVar(@TypeOf(y))) *autodiff.Tape(meta.Scalar(@TypeOf(y))) else *autodiff.Tape(meta.Scalar(@TypeOf(z))) {
    if (comptime isVar(@TypeOf(x))) {
        switch (x) {
            .tracked => |t| return t.tape,
            .constant => {},
        }
    }

    if (comptime isVar(@TypeOf(y))) {
        switch (y) {
            .tracked => |t| return t.tape,
            .constant => {},
        }
    }

    if (comptime isVar(@TypeOf(z))) {
        switch (z) {
            .tracked => |t| return t.tape,
            .constant => {},
        }
    }

    unreachable;
}

inline fn idOf(x: anytype) usize {
    return if (comptime isVar(@TypeOf(x)))
        switch (x) {
            .tracked => |t| t.id,
            .constant => numeric.highest(usize),
        }
    else
        numeric.highest(usize);
}
