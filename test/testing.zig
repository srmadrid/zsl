//! Helpers shared by the unit tests of every module.

const std = @import("std");

const zsl = @import("zsl");

/// Converts any numeric value to `cf64`, for comparisons.
pub fn toComplex(x: anytype) zsl.numeric.cf64 {
    const X = @TypeOf(x);

    if (comptime zsl.numeric.isComplex(X))
        return .{ .re = toReal(zsl.numeric.re(x)), .im = toReal(zsl.numeric.im(x)) };

    return .{ .re = toReal(x), .im = 0 };
}

/// Converts any real numeric value to `f64`, for comparisons.
pub fn toReal(x: anytype) f64 {
    const X = @TypeOf(x);

    if (comptime X == bool)
        return if (x) 1 else 0;

    return zsl.numeric.cast(f64, x);
}

/// Expects `actual` to be within `tolerance` of `expected`, relative to
/// `max(1, |expected|)`, for any numeric types (complex values are compared
/// by their distance).
pub fn expectApproxEq(expected: anytype, actual: anytype, tolerance: f64) !void {
    const e = toComplex(expected);
    const a = toComplex(actual);

    if (std.math.isNan(e.re) or std.math.isNan(e.im)) {
        if (std.math.isNan(a.re) or std.math.isNan(a.im))
            return;

        std.debug.print("expected NaN, found {any}\n", .{a});
        return error.TestExpectedApproxEq;
    }

    if (std.math.isInf(e.re) or std.math.isInf(e.im)) {
        if (e.re == a.re and e.im == a.im)
            return;

        std.debug.print("expected {any}, found {any}\n", .{ e, a });
        return error.TestExpectedApproxEq;
    }

    const scale = @max(1.0, std.math.hypot(e.re, e.im));
    const diff = std.math.hypot(e.re - a.re, e.im - a.im);
    if (!(diff <= tolerance * scale)) {
        std.debug.print("expected {any}, found {any} (difference {e})\n", .{ e, a, diff });
        return error.TestExpectedApproxEq;
    }
}

/// Expects `actual` to equal `expected` (with `zsl.numeric.eq`).
pub fn expectEq(expected: anytype, actual: anytype) !void {
    if (!zsl.numeric.eq(expected, actual)) {
        std.debug.print("expected {any}, found {any}\n", .{ expected, actual });
        return error.TestExpectedEqual;
    }
}

/// A random value of the numeric type `N`, with parts uniform in `[-1, 1)`
/// (small integers for integral types).
pub fn random(comptime N: type, rand: std.Random) N {
    if (comptime zsl.numeric.isComplex(N))
        return zsl.numeric.cast(N, zsl.numeric.cf64{ .re = 2 * rand.float(f64) - 1, .im = 2 * rand.float(f64) - 1 });

    if (comptime zsl.numeric.isIntegral(N))
        return zsl.numeric.cast(N, rand.intRangeAtMost(i8, if (comptime zsl.numeric.isUnsigned(N)) 0 else -9, 9));

    return zsl.numeric.cast(N, 2 * rand.float(f64) - 1);
}

/// The length of any vector.
pub fn lenOf(v: anytype) usize {
    const V = @TypeOf(v);
    return if (comptime zsl.vector.isStatic(V)) V.len else v.len;
}

/// Expects two vectors (of any storage and numeric types) to have the same
/// length and approximately equal elements.
pub fn expectVectorApproxEq(expected: anytype, actual: anytype, tolerance: f64) !void {
    if (lenOf(expected) != lenOf(actual)) {
        std.debug.print("expected length {d}, found {d}\n", .{ lenOf(expected), lenOf(actual) });
        return error.TestExpectedEqual;
    }

    for (0..lenOf(expected)) |i| {
        expectApproxEq(expected.getAssumeInBounds(i), actual.getAssumeInBounds(i), tolerance) catch |err| {
            std.debug.print("at index {d}\n", .{i});
            return err;
        };
    }
}

/// The rows and columns of any matrix.
pub fn shapeOf(m: anytype) [2]usize {
    const M = @TypeOf(m);
    return if (comptime zsl.matrix.isStatic(M)) .{ M.rows, M.cols } else .{ m.rows, m.cols };
}

/// Expects two matrices (of any kind, storage and numeric types) to have the
/// same shape and approximately equal elements.
pub fn expectMatrixApproxEq(expected: anytype, actual: anytype, tolerance: f64) !void {
    const se = shapeOf(expected);
    const sa = shapeOf(actual);
    if (se[0] != sa[0] or se[1] != sa[1]) {
        std.debug.print("expected shape {d}x{d}, found {d}x{d}\n", .{ se[0], se[1], sa[0], sa[1] });
        return error.TestExpectedEqual;
    }

    for (0..se[0]) |r| {
        for (0..se[1]) |c| {
            expectApproxEq(try expected.get(r, c), try actual.get(r, c), tolerance) catch |err| {
                std.debug.print("at ({d}, {d})\n", .{ r, c });
                return err;
            };
        }
    }
}

/// Expects two arrays (of any storage and numeric types) to have the same
/// shape and approximately equal elements.
pub fn expectArrayApproxEq(expected: anytype, actual: anytype, tolerance: f64) !void {
    const E = @TypeOf(expected);
    const A = @TypeOf(actual);

    const shape_e: []const usize = if (comptime zsl.array.isStatic(E)) E.shape[0..E.ndim] else expected.shape[0..expected.ndim];
    const shape_a: []const usize = if (comptime zsl.array.isStatic(A)) A.shape[0..A.ndim] else actual.shape[0..actual.ndim];

    if (!std.mem.eql(usize, shape_e, shape_a)) {
        std.debug.print("expected shape {any}, found {any}\n", .{ shape_e, shape_a });
        return error.TestExpectedEqual;
    }

    var index: [zsl.array.max_dimensions]usize = @splat(0);
    var size: usize = 1;
    for (shape_e) |d| size *= d;

    for (0..size) |_| {
        expectApproxEq(try expected.get(index[0..shape_e.len]), try actual.get(index[0..shape_e.len]), tolerance) catch |err| {
            std.debug.print("at {any}\n", .{index[0..shape_e.len]});
            return err;
        };

        var axis = shape_e.len;
        while (axis > 0) {
            axis -= 1;
            index[axis] += 1;
            if (index[axis] < shape_e[axis]) break;
            index[axis] = 0;
        }
    }
}
