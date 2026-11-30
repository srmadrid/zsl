const std = @import("std");

const meta = @import("meta");

fn twice(x: f64) f64 {
    return 2 * x;
}

const Scale = struct {
    by: f64,

    pub fn eval(self: Scale, x: f64) f64 {
        return self.by * x;
    }
};

fn failing(x: f64) error{Negative}!f64 {
    return if (x < 0) error.Negative else x;
}

test "meta: callables" {
    try std.testing.expect(meta.isCallable(@TypeOf(twice)));
    try std.testing.expect(meta.isCallable(Scale));
    try std.testing.expect(!meta.isCallable(f64));

    try std.testing.expectEqual(@as(f64, 6), meta.call(twice, .{3}));
    try std.testing.expectEqual(@as(f64, 9), meta.call(Scale{ .by = 3 }, .{3}));
    try std.testing.expectError(error.Negative, meta.call(failing, .{-1}));

    try std.testing.expectEqual(f64, meta.Payload(error{A}!f64));
    try std.testing.expectEqual(f64, meta.Payload(f64));
    try std.testing.expectEqual(error{A}, meta.ErrorSet(error{A}!f64));
    try std.testing.expectEqual(error{}, meta.ErrorSet(f64));
    try std.testing.expectEqual(error{A}!void, meta.Fallible(error{A}!f64, void));
    try std.testing.expectEqual(void, meta.Fallible(f64, void));

    // Functions are stored as nothing, other callables as themselves.
    try std.testing.expectEqual(void, meta.Stored(@TypeOf(twice)));
    try std.testing.expectEqual(Scale, meta.Stored(Scale));
}

test "meta: pointers" {
    var x: f64 = 1;
    try std.testing.expect(meta.isPointer(*f64));
    try std.testing.expect(meta.isMutablePointer(@TypeOf(&x)));
    try std.testing.expect(!meta.isMutablePointer(*const f64));
    try std.testing.expect(meta.isConstPointer(*const f64));
    try std.testing.expectEqual(f64, meta.Child(*const f64));
}
