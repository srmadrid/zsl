//! Namespace for complex operations.

const std = @import("std");

const meta = @import("../meta.zig");

const numeric = @import("../numeric.zig");

/// 32-bit complex type.
pub const cf16 = numeric.Complex(f16);
/// 64-bit complex type.
pub const cf32 = numeric.Complex(f32);
/// 128-bit complex type.
pub const cf64 = numeric.Complex(f64);
/// 160-bit complex type.
pub const cf80 = numeric.Complex(f80);
/// 256-bit complex type.
pub const cf128 = numeric.Complex(f128);
/// Compile-time complex type.
pub const comptime_complex = numeric.Complex(comptime_float);

pub fn Complex(comptime N: type) type {
    if (!meta.isNumeric(N) or (meta.numericType(N) != .float and meta.numericType(N) != .dyadic))
        @compileError("zsl.numeric.Complex: N must be a float or dyadic type, got \n\tN = " ++ @typeName(N) ++ "\n");

    return struct {
        re: N,
        im: N,

        pub const _descriptor: numeric.Descriptor = .{ .kind = .complex };

        // Type signature
        pub const is_numeric = true;
        pub const is_complex = true;

        pub const Accumulator = numeric.Complex(meta.Accumulator(N));
        pub const Real = N;
        pub const Scalar = N;

        /// Initializes a complex from any numeric value.
        ///
        /// ## Arguments
        /// * `value` (`anytype`): The value to set the complex to. Must be a
        ///   numeric.
        ///
        /// ## Returns
        /// `Complex(N)`: The new complex.
        pub fn initValue(value: anytype) numeric.Complex(N) {
            const V: type = @TypeOf(value);

            comptime if (!meta.isNumeric(V))
                @compileError("zsl.numeric.Complex(N).initValue: value must be a numeric, got \n\tvalue: " ++ @typeName(V) ++ "\n");

            switch (comptime meta.numericType(V)) {
                .bool, .int, .float, .dyadic => return .{
                    .re = numeric.cast(N, value),
                    .im = numeric.cast(N, 0),
                },
                .complex => return .{
                    .re = numeric.cast(N, numeric.re(value)),
                    .im = numeric.cast(N, numeric.im(value)),
                },
                .custom => return numeric.cast(numeric.Complex(N), value),
            }
        }

        pub fn toInt(self: numeric.Complex(N), comptime Int: type) Int {
            return numeric.cast(Int, self.re);
        }

        pub fn toFloat(self: numeric.Complex(N), comptime Float: type) Float {
            return numeric.cast(Float, self.re);
        }

        /// Formats the complex as `a + bi` or `a - bi`. Used by `std.Io.Writer`
        /// for the `{d}`, `{e}` and `{E}` specifiers: precision applies to both
        /// parts, and width, alignment and fill apply to the whole number.
        pub fn formatNumber(self: numeric.Complex(N), w: *std.Io.Writer, options: std.fmt.Number) std.Io.Writer.Error!void {
            var buf: [512]u8 = undefined;
            var sub: std.Io.Writer = .fixed(&buf);

            var part_options = options;
            part_options.width = null;

            formatPart(&sub, self.re, part_options) catch {};
            const im_negative = numeric.lt(self.im, 0);
            sub.writeAll(if (im_negative) " - " else " + ") catch {};
            formatPart(&sub, numeric.abs(self.im), part_options) catch {};
            sub.writeByte('i') catch {};

            const printed = sub.buffered();
            return w.alignBuffer(printed, options.width orelse printed.len, options.alignment, options.fill);
        }

        /// Formats the complex as `a + bi` with default options (`{f}`).
        pub fn format(self: numeric.Complex(N), w: *std.Io.Writer) std.Io.Writer.Error!void {
            return self.formatNumber(w, .{});
        }

        fn formatPart(w: *std.Io.Writer, x: N, options: std.fmt.Number) std.Io.Writer.Error!void {
            if (comptime meta.numericType(N) == .float)
                return w.printFloat(x, options)
            else
                return x.formatNumber(w, options);
        }
    };
}
