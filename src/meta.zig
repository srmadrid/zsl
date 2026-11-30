//! Namespace for type utilities.

const meta = @This();

const std = @import("std");

/// The contract convention: how types opt into the concepts of zsl.
pub const contract = @import("meta/contract.zig");

/// The descriptor convention: how zsl recognizes its own types.
pub const descriptor = @import("meta/descriptor.zig");

/// Returns the child type of a pointer or SIMD vector type, or `T` itself.
///
/// ## Arguments
/// * `T` (`comptime type`): The type.
///
/// ## Returns
/// `type`: The child type of a pointer or SIMD vector type.
pub fn Child(comptime T: type) type {
    return switch (comptime @typeInfo(T)) {
        .pointer => |info| info.child,
        .vector => |info| info.child,
        else => T,
    };
}

/// Returns `true` if `T` is a one-item (or C) pointer type.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a one-item pointer type, `false` otherwise.
pub fn isPointer(comptime T: type) bool {
    return comptime switch (@typeInfo(T)) {
        .pointer => |info| info.size == .one or info.size == .c,
        else => false,
    };
}

/// Returns `true` if `T` is a one-item pointer to mutable memory, the type of
/// every `...Into` output parameter.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a mutable one-item pointer type, `false`
/// otherwise.
pub fn isMutablePointer(comptime T: type) bool {
    return comptime isPointer(T) and !isConstPointer(T);
}

/// Returns `true` if `T` is a many-item (or C) pointer type.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a many-item pointer type, `false` otherwise.
pub fn isManyItemPointer(comptime T: type) bool {
    return comptime switch (@typeInfo(T)) {
        .pointer => |info| info.size == .many or info.size == .c,
        else => false,
    };
}

/// Returns `true` if `T` is a pointer (of any size, slices included) to
/// constant memory.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is a pointer type to constant memory, `false`
/// otherwise.
pub fn isConstPointer(comptime T: type) bool {
    return comptime switch (@typeInfo(T)) {
        .pointer => |info| info.attrs.@"const",
        else => false,
    };
}

/// Returns `true` if `F` is the type of a callable: a function, or a type
/// declaring an `eval` method. A value of the latter is a closure: it carries
/// the context of the operation (coefficients, a tape, ...), and `eval`
/// receives it as its first argument.
///
/// ```zig
/// const Axpby = struct {
///     a: f64,
///     b: f64,
///
///     pub fn eval(self: Axpby, x: f64, y: f64) f64 {
///         return self.a * x + self.b * y;
///     }
/// };
/// ```
///
/// Every zsl function taking an operation (`array.apply`, ...) accepts both.
///
/// ## Arguments
/// * `F` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `F` is the type of a callable, `false` otherwise.
pub fn isCallable(comptime F: type) bool {
    return comptime switch (@typeInfo(F)) {
        .@"fn" => true,
        .pointer => |info| info.size == .one and @typeInfo(info.child) == .@"fn",
        .@"struct", .@"union", .@"enum", .@"opaque" => @hasDecl(F, "eval") and @typeInfo(@TypeOf(F.eval)) == .@"fn",
        else => false,
    };
}

/// Calls the callable `f` (a function, or a value whose type declares an `eval`
/// method; see `isCallable`) with the tuple of arguments `args`.
///
/// ## Signature
/// ```zig
/// meta.call(f: F, args: Args) R
/// ```
///
/// ## Arguments
/// * `f` (`anytype`): The callable.
/// * `args` (`anytype`): The tuple of arguments.
///
/// ## Returns
/// `R`: The value the call returns.
pub inline fn call(f: anytype, args: anytype) @TypeOf(if (@typeInfo(@TypeOf(f)) == .@"fn" or @typeInfo(@TypeOf(f)) == .pointer)
    @call(.auto, f, args)
else
    @call(.auto, @TypeOf(f).eval, .{f} ++ args)) {
    const F: type = @TypeOf(f);

    comptime if (!isCallable(F))
        @compileError("zsl.meta.call: f must be a function or a value of a type declaring an `eval` method, got\n\tf: " ++ @typeName(F) ++ "\n");

    if (comptime @typeInfo(F) == .@"fn" or @typeInfo(F) == .pointer)
        return @call(.auto, f, args)
    else
        return @call(.auto, F.eval, .{f} ++ args);
}

/// The type a struct field holding the callable of type `F` has. `void` for
/// functions, which are comptime-known and called directly (see `meta.stored`),
/// and `F` itself for closures.
///
/// ## Arguments
/// * `F` (`comptime type`): The type of the callable.
///
/// ## Returns
/// `type`: The type of the field.
pub fn Stored(comptime F: type) type {
    return if (@typeInfo(F) == .@"fn") void else F;
}

/// Returns the callable `f` as a struct field of type `meta.Stored(@TypeOf(f))`
/// holds it.
///
/// ## Signature
/// ```zig
/// meta.stored(f: F) meta.Stored(F)
/// ```
///
/// ## Arguments
/// * `f` (`anytype`): The callable.
///
/// ## Returns
/// `meta.Stored(@TypeOf(f))`: The value of the field. `{}` for functions, `f`
/// itself for closures.
pub inline fn stored(f: anytype) meta.Stored(@TypeOf(f)) {
    return if (comptime @typeInfo(@TypeOf(f)) == .@"fn") {} else f;
}

/// The error set of `T` if it is an error union, or the empty error set.
///
/// ## Arguments
/// * `T` (`comptime type`): The type.
///
/// ## Returns
/// `type`: The error set.
pub fn ErrorSet(comptime T: type) type {
    return switch (@typeInfo(T)) {
        .error_union => |info| info.error_set,
        else => error{},
    };
}

/// The payload of `T` if it is an error union, or `T` itself.
///
/// ## Arguments
/// * `T` (`comptime type`): The type.
///
/// ## Returns
/// `type`: The payload.
pub fn Payload(comptime T: type) type {
    return switch (@typeInfo(T)) {
        .error_union => |info| info.payload,
        else => T,
    };
}

/// `E!T`, with `E` the error set of `R` if `R` is an error union, or `T` itself
/// otherwise. The return type of a function returning `T` that propagates the
/// errors of a callable returning `R`.
///
/// ## Arguments
/// * `R` (`comptime type`): The return type of the callable.
/// * `T` (`comptime type`): The type of the value returned.
///
/// ## Returns
/// `type`: The return type.
pub fn Fallible(comptime R: type, comptime T: type) type {
    return switch (@typeInfo(R)) {
        .error_union => |info| info.error_set!T,
        else => T,
    };
}

/// The payload of `result`, an error union whose errors other than
/// `error.OutOfMemory` cannot occur (e.g., an `init` with the dimensions of a
/// valid operand), narrowing its error set to `std.mem.Allocator.Error`.
pub fn onlyOutOfMemory(result: anytype) std.mem.Allocator.Error!meta.Payload(@TypeOf(result)) {
    return result catch |err| switch (err) {
        error.OutOfMemory => error.OutOfMemory,
        else => unreachable,
    };
}

const numeric = @import("numeric.zig");
const matrix = @import("matrix.zig");

pub const standard_integer_types: [10]type = .{
    u8,   u16,
    u32,  u64,
    u128, i8,
    i16,  i32,
    i64,  i128,
};

pub const IterationOrder = enum {
    left_to_right,
    right_to_left,
};

/// `meta.NumericType` represents the different numeric types supported by the
/// library. It is used to categorize types based on their properties.
///
/// ## Values
/// * `bool`: Represents the boolean type (`bool`).
/// * `int`: Represents integer types:
///   * `usize`, `u8`, `u16`, `u32`, `u64`, `u128`
///   * `isize`, `i8`, `i16`, `i32`, `i64`, `i128`
///   * `uX`, `iX` (where X is any bit size)
///   * `comptime_int`
/// * `float`: Represents floating point types:
///   * `f16`, `f32`, `f64`, `f80`, `f128`
///   * `comptime_float`
/// * `dyadic`: Represents dyadic rational types (`Dyadic(...)`).
/// * `complex`: Represents complex types:
///   * `cf16`, `cf32`, `cf64`, `cf80`, `cf128`
///   * `Complex(Dyadic(...))`
///   * `Complex(<custom>)`
///   * `comptime_complex`
/// * `custom`: Represents custom user-defined numeric types.
pub const NumericType = enum {
    bool,
    int,
    float,
    dyadic,
    complex,
    custom,

    pub fn lt(self: NumericType, other: NumericType) bool {
        return @backingInt(self) < @backingInt(other);
    }

    pub fn le(self: NumericType, other: NumericType) bool {
        return @backingInt(self) <= @backingInt(other);
    }

    pub fn gt(self: NumericType, other: NumericType) bool {
        return @backingInt(self) > @backingInt(other);
    }

    pub fn ge(self: NumericType, other: NumericType) bool {
        return @backingInt(self) >= @backingInt(other);
    }
};

pub const VectorType = enum {
    static,
    dense,
    sparse,
    numeric, // Fallback for numeric types that are not vectors
};

pub const MatrixType = enum {
    general_static,
    general_dense,
    general_sparse,
    symmetric_static,
    symmetric_dense,
    symmetric_sparse,
    hermitian_static,
    hermitian_dense,
    hermitian_sparse,
    triangular_static,
    triangular_dense,
    triangular_sparse,
    diagonal_static,
    diagonal_sparse,
    permutation_static,
    permutation_sparse,
    builder_sparse,
    numeric, // Fallback for numeric types that are not matrices
};

pub const MatrixKind = enum {
    general,
    symmetric,
    hermitian,
    triangular,
    builder,
    diagonal,
    permutation,
    numeric,
};

pub const MatrixStorage = enum {
    static,
    dense,
    sparse,
    numeric,
};

pub const ArrayType = enum {
    static,
    dense,
    sparse,
    builder_sparse,
    numeric, // Fallback for numeric types that are not arrays
};

pub const PolyType = enum {
    static,
    dense,
    sparse,
    numeric, // Fallback for numeric types that are not polynomials
};

pub const Domain = enum {
    numeric,
    vector,
    matrix,
    array,
    poly,
};

/// A useless allocator that does nothing, always signalling allocation failure.
pub const useless_allocator: std.mem.Allocator = .{
    .ptr = undefined,
    .vtable = &vtable,
};

const vtable: std.mem.Allocator.VTable = .{
    .alloc = alloc,
    .resize = resize,
    .remap = remap,
    .free = free,
};

fn alloc(context: *anyopaque, len: usize, alignment: std.mem.Alignment, ra: usize) ?[*]u8 {
    _ = context;
    _ = len;
    _ = alignment;
    _ = ra;

    return null;
}

fn resize(context: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, ra: usize) bool {
    _ = context;
    _ = memory;
    _ = alignment;
    _ = new_len;
    _ = ra;

    return false;
}

fn remap(context: *anyopaque, memory: []u8, alignment: std.mem.Alignment, new_len: usize, ra: usize) ?[*]u8 {
    _ = context;
    _ = memory;
    _ = alignment;
    _ = new_len;
    _ = ra;

    return null;
}

fn free(context: *anyopaque, memory: []u8, alignment: std.mem.Alignment, ra: usize) void {
    _ = context;
    _ = memory;
    _ = alignment;
    _ = ra;

    return;
}

/// Checks the the input type `N` and returns the corresponding
/// `meta.NumericType`.
///
/// Checks that the input type is a supported numeric type and returns the
/// corresponding `meta.NumericType` enum value. If the type is not supported,
/// it will raise a compile error.
///
/// ## Arguments
/// * `N` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.NumericType`: The corresponding `meta.NumericType` enum value.
pub inline fn numericType(comptime N: type) NumericType {
    @setEvalBranchQuota(10_000);

    switch (comptime @typeInfo(N)) {
        .bool => return .bool,
        .int, .comptime_int => return .int,
        .float, .comptime_float => return .float,
        .@"struct", .@"union" => {
            comptime if (!hasBoolDecl(N, "is_numeric"))
                @compileError("zsl.meta.numericType: " ++ @typeName(N) ++ " must declare 'is_numeric = true' to be detected as a numeric type");

            comptime if (@hasDecl(N, "Mantissa") and @hasDecl(N, "Exponent") and
                @typeInfo(N.Mantissa) == .int and @typeInfo(N.Mantissa).int.signedness == .unsigned and
                @typeInfo(N.Exponent) == .int and @typeInfo(N.Exponent).int.signedness == .signed and
                N == numeric.Dyadic(@typeInfo(N.Mantissa).int.bits, @typeInfo(N.Exponent).int.bits))
                return .dyadic;

            comptime if (@hasField(N, "re") and @hasField(N, "im")) {
                const Re = @TypeOf(@field(@as(N, undefined), "re"));
                const Im = @TypeOf(@field(@as(N, undefined), "im"));

                if (Re == Im and isNumeric(Re))
                    return .complex;
            };

            return .custom;
        },
        else => @compileError("zsl.meta.numericType: " ++ @typeName(N) ++ " is not a supported numeric type"),
    }
}

/// Determines the vector type of the input type `V`.
///
/// ## Arguments
/// * `V` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.VectorType`: The corresponding `meta.VectorType` enum value.
pub fn vectorType(comptime V: type) VectorType {
    if (comptime isStaticVector(V))
        return .static;

    if (comptime isDenseVector(V))
        return .dense;

    if (comptime isSparseVector(V))
        return .sparse;

    return .numeric; // Fallback for numeric types that are not vectors
}

/// Determines the matrix type of the input type `M`.
///
/// ## Arguments
/// * `M` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.MatrixType`: The corresponding `meta.MatrixType` enum value.
pub fn matrixType(comptime M: type) MatrixType {
    if (comptime isGeneralStaticMatrix(M))
        return .general_static;

    if (comptime isSymmetricStaticMatrix(M))
        return .symmetric_static;

    if (comptime isHermitianStaticMatrix(M))
        return .hermitian_static;

    if (comptime isTriangularStaticMatrix(M))
        return .triangular_static;

    if (comptime isDiagonalStaticMatrix(M))
        return .diagonal_static;

    if (comptime isPermutationStaticMatrix(M))
        return .permutation_static;

    if (comptime isGeneralDenseMatrix(M))
        return .general_dense;

    if (comptime isSymmetricDenseMatrix(M))
        return .symmetric_dense;

    if (comptime isHermitianDenseMatrix(M))
        return .hermitian_dense;

    if (comptime isTriangularDenseMatrix(M))
        return .triangular_dense;

    if (comptime isGeneralSparseMatrix(M))
        return .general_sparse;

    if (comptime isSymmetricSparseMatrix(M))
        return .symmetric_sparse;

    if (comptime isHermitianSparseMatrix(M))
        return .hermitian_sparse;

    if (comptime isTriangularSparseMatrix(M))
        return .triangular_sparse;

    if (comptime isDiagonalSparseMatrix(M))
        return .diagonal_sparse;

    if (comptime isPermutationSparseMatrix(M))
        return .permutation_sparse;

    if (comptime isBuilderSparseMatrix(M))
        return .builder_sparse;

    return .numeric; // Fallback for numeric types that are not matrices
}

pub fn matrixKind(comptime M: type) MatrixKind {
    if (comptime isGeneralMatrix(M))
        return .general;

    if (comptime isSymmetricMatrix(M))
        return .symmetric;

    if (comptime isHermitianMatrix(M))
        return .hermitian;

    if (comptime isTriangularMatrix(M))
        return .triangular;

    if (comptime isDiagonalMatrix(M))
        return .diagonal;

    if (comptime isPermutationMatrix(M))
        return .permutation;

    return .numeric; // Fallback for numeric types that are not matrices
}

pub fn matrixStorage(comptime M: type) MatrixStorage {
    if (comptime isStaticMatrix(M))
        return .static;

    if (comptime isDenseMatrix(M))
        return .dense;

    if (comptime isSparseMatrix(M))
        return .sparse;

    return .numeric; // Fallback for numeric types that are not matrices
}

/// Determines the array type of the input type `A`.
///
/// ## Arguments
/// * `A` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.ArrayType`: The corresponding `meta.ArrayType` enum value.
pub fn arrayType(comptime A: type) ArrayType {
    if (comptime isStaticArray(A))
        return .static;

    if (comptime isDenseArray(A))
        return .dense;

    if (comptime isSparseArray(A))
        return .sparse;

    if (comptime isBuilderSparseArray(A))
        return .builder_sparse;

    return .numeric; // Fallback for numeric types that are not arrays
}

/// Determines the polynomial type of the input type `P`.
///
/// ## Arguments
/// * `P` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.PolyType`: The corresponding `meta.PolyType` enum value.
pub fn polyType(comptime V: type) PolyType {
    if (comptime isStaticPoly(V))
        return .static;

    if (comptime isDensePoly(V))
        return .dense;

    if (comptime isSparsePoly(V))
        return .sparse;

    return .numeric; // Fallback for numeric types that are not polynomials
}

/// Determines the domain of the input type `T`.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `meta.Domain`: The corresponding `meta.Domain` enum value.
pub fn domain(comptime T: type) Domain {
    if (comptime isNumeric(T))
        return .numeric;

    if (comptime isVector(T))
        return .vector;

    if (comptime isMatrix(T))
        return .matrix;

    if (comptime isArray(T))
        return .array;

    if (comptime isPoly(T))
        return .poly;

    @compileError("zsl.meta.domain: " ++ @typeName(T) ++ " does not belong to any supported domain");
}

pub const isSupportedType = @import("meta/type_checks.zig").isSupportedType;
pub const isSlice = @import("meta/type_checks.zig").isSlice;
pub const isSimdVector = @import("meta/type_checks.zig").isSimdVector;
pub const isNumeric = @import("meta/type_checks.zig").isNumeric;
pub const isCustomNumeric = @import("meta/type_checks.zig").isCustomNumeric;
pub const isVector = @import("meta/type_checks.zig").isVector;
pub const isStaticVector = @import("meta/type_checks.zig").isStaticVector;
pub const isDenseVector = @import("meta/type_checks.zig").isDenseVector;
pub const isSparseVector = @import("meta/type_checks.zig").isSparseVector;
pub const isMatrix = @import("meta/type_checks.zig").isMatrix;
pub const isSquareMatrix = @import("meta/type_checks.zig").isSquareMatrix;
pub const isGeneralStaticMatrix = @import("meta/type_checks.zig").isGeneralStaticMatrix;
pub const isSymmetricStaticMatrix = @import("meta/type_checks.zig").isSymmetricStaticMatrix;
pub const isHermitianStaticMatrix = @import("meta/type_checks.zig").isHermitianStaticMatrix;
pub const isTriangularStaticMatrix = @import("meta/type_checks.zig").isTriangularStaticMatrix;
pub const isDiagonalStaticMatrix = @import("meta/type_checks.zig").isDiagonalStaticMatrix;
pub const isPermutationStaticMatrix = @import("meta/type_checks.zig").isPermutationStaticMatrix;
pub const isGeneralDenseMatrix = @import("meta/type_checks.zig").isGeneralDenseMatrix;
pub const isSymmetricDenseMatrix = @import("meta/type_checks.zig").isSymmetricDenseMatrix;
pub const isHermitianDenseMatrix = @import("meta/type_checks.zig").isHermitianDenseMatrix;
pub const isTriangularDenseMatrix = @import("meta/type_checks.zig").isTriangularDenseMatrix;
pub const isGeneralSparseMatrix = @import("meta/type_checks.zig").isGeneralSparseMatrix;
pub const isSymmetricSparseMatrix = @import("meta/type_checks.zig").isSymmetricSparseMatrix;
pub const isHermitianSparseMatrix = @import("meta/type_checks.zig").isHermitianSparseMatrix;
pub const isTriangularSparseMatrix = @import("meta/type_checks.zig").isTriangularSparseMatrix;
pub const isDiagonalSparseMatrix = @import("meta/type_checks.zig").isDiagonalSparseMatrix;
pub const isPermutationSparseMatrix = @import("meta/type_checks.zig").isPermutationSparseMatrix;
pub const isBuilderSparseMatrix = @import("meta/type_checks.zig").isBuilderSparseMatrix;
pub const isGeneralMatrix = @import("meta/type_checks.zig").isGeneralMatrix;
pub const isSymmetricMatrix = @import("meta/type_checks.zig").isSymmetricMatrix;
pub const isHermitianMatrix = @import("meta/type_checks.zig").isHermitianMatrix;
pub const isTriangularMatrix = @import("meta/type_checks.zig").isTriangularMatrix;
pub const isDiagonalMatrix = @import("meta/type_checks.zig").isDiagonalMatrix;
pub const isPermutationMatrix = @import("meta/type_checks.zig").isPermutationMatrix;
pub const isBuilderMatrix = @import("meta/type_checks.zig").isBuilderMatrix;
pub const isStaticMatrix = @import("meta/type_checks.zig").isStaticMatrix;
pub const isDenseMatrix = @import("meta/type_checks.zig").isDenseMatrix;
pub const isSparseMatrix = @import("meta/type_checks.zig").isSparseMatrix;
pub const isArray = @import("meta/type_checks.zig").isArray;
pub const isStaticArray = @import("meta/type_checks.zig").isStaticArray;
pub const isDenseArray = @import("meta/type_checks.zig").isDenseArray;
pub const isSparseArray = @import("meta/type_checks.zig").isSparseArray;
pub const isBuilderSparseArray = @import("meta/type_checks.zig").isBuilderSparseArray;
pub const isPoly = @import("meta/type_checks.zig").isPoly;
pub const isStaticPoly = @import("meta/type_checks.zig").isStaticPoly;
pub const isDensePoly = @import("meta/type_checks.zig").isDensePoly;
pub const isSparsePoly = @import("meta/type_checks.zig").isSparsePoly;
pub const isIntegral = @import("meta/type_checks.zig").isIntegral;
pub const isNonIntegral = @import("meta/type_checks.zig").isNonIntegral;
pub const isReal = @import("meta/type_checks.zig").isReal;
pub const isComplex = @import("meta/type_checks.zig").isComplex;
pub const isSigned = @import("meta/type_checks.zig").isSigned;
pub const isUnsigned = @import("meta/type_checks.zig").isUnsigned;

/// Suggests a SIMD vector length for operating on elements of type `N`, or
/// `null` if `N` is not a type that maps to hardware vectors (dyadic and custom
/// numerics). For complex types, the length suggested for the underlying scalar
/// is halved. Unlike `std.simd.suggestVectorLength`, this function accepts any
/// numeric type.
///
/// ## Arguments
/// * `N` (`comptime type`): The element type.
///
/// ## Returns
/// `?comptime_int`: The suggested vector length, or `null`.
pub fn suggestVectorLength(comptime N: type) ?comptime_int {
    return switch (comptime @typeInfo(N)) {
        .bool, .int, .float => std.simd.suggestVectorLength(N),
        .comptime_int, .comptime_float => null,
        else => if (comptime isNumeric(N) and numericType(N) == .complex and isNumeric(Scalar(N)) and numericType(Scalar(N)) == .float)
            @max(1, @divFloor(std.simd.suggestVectorLength(Scalar(N)) orelse return null, 2))
        else
            null,
    };
}

/// Determines the safe accumulator type for a given numeric type to prevent
/// overflow or catastrophic precision loss during loop summation.
///
/// ## Arguments
/// * `N` (`type`): The base type being accumulated.
///
/// ## Returns
/// `type`: The widened or stable type suitable for loop accumulation.
pub fn Accumulator(comptime N: type) type {
    comptime if (!isNumeric(N))
        @compileError("zsl.meta.Accumulator: N must be a numeric type, got \n\tN = " ++ @typeName(N) ++ "\n");

    switch (comptime numericType(N)) {
        .bool => return usize,
        .int => {
            const info = @typeInfo(N).int;
            return if (comptime info.bits < 64)
                (if (comptime info.signedness == .signed) i64 else u64)
            else
                N;
        },
        .float => {
            return if (comptime @typeInfo(N).float.bits <= 16) f32 else N;
        },
        .dyadic => return N.Accumulator,
        .complex => return N.Accumulator,
        .custom => {
            if (comptime !@hasDecl(N, "Accumulator"))
                @compileError("zsl.meta.Accumulator: custom numeric type " ++ @typeName(N) ++ " must have an `Accumulator` declaration");

            return N.Accumulator;
        },
    }
}

/// Returns the input type as is, without any modifications.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to return.
///
/// ## Returns
/// `type`: The input type `T`.
pub fn Identity(comptime T: type) type {
    return T;
}

/// Returns the scalar type of a given numeric type.
///
/// ## Arguments
/// * `N` (`comptime type`): The type to get the scalar type of. Must be a
///   numeric type.
///
/// ## Returns
/// `type`: The scalar type of the input type.
pub fn Scalar(comptime N: type) type {
    comptime if (!isNumeric(N))
        @compileError("zsl.meta.Scalar: N must be a numeric type, got \n\tN = " ++ @typeName(N) ++ "\n");

    switch (comptime numericType(N)) {
        .bool => return N,
        .int => return N,
        .float => return N,
        .dyadic => return N,
        .complex => switch (comptime N) {
            std.math.Complex(f16) => return f16,
            std.math.Complex(f32) => return f32,
            std.math.Complex(f64) => return f64,
            std.math.Complex(f80) => return f80,
            std.math.Complex(f128) => return f128,
            std.math.Complex(comptime_float) => return comptime_float,
            else => return N.Scalar,
        },
        .custom => {
            if (comptime !@hasDecl(N, "Scalar"))
                @compileError("zsl.meta.Scalar: custom numeric type " ++ @typeName(N) ++ " must have a `Scalar` declaration");

            return N.Scalar;
        },
    }
}

pub fn Real(comptime N: type) type {
    comptime if (!isNumeric(N))
        @compileError("zsl.meta.Real: N must be a numeric type, got \n\tN = " ++ @typeName(N) ++ "\n");

    switch (comptime numericType(N)) {
        .bool => return N,
        .int => return N,
        .float => return N,
        .dyadic => return N,
        .complex => switch (comptime N) {
            std.math.Complex(f16) => return f16,
            std.math.Complex(f32) => return f32,
            std.math.Complex(f64) => return f64,
            std.math.Complex(f80) => return f80,
            std.math.Complex(f128) => return f128,
            std.math.Complex(comptime_float) => return comptime_float,
            else => return N.Real,
        },
        .custom => {
            if (comptime !@hasDecl(N, "Real"))
                @compileError("zsl.meta.Real: custom numeric type " ++ @typeName(N) ++ " must have a `Real` declaration");

            return N.Real;
        },
    }
}

/// Returns the underlying numeric type of a given numeric type, vector, matrix
/// or array.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to get the numeric type of. Must be a
///   numeric type, vector, matrix, or array.
///
/// ## Returns
/// `type`: The underlying numeric type of the input type.
pub fn Numeric(comptime T: type) type {
    if (comptime !isSupportedType(T))
        @compileError("zsl.meta.Numeric: " ++ @typeName(T) ++ " is not a supported type");

    switch (comptime domain(T)) {
        .numeric => return T,
        .vector => switch (comptime vectorType(T)) {
            else => return T.Numeric,
            .numeric => return T,
        },
        .matrix => switch (comptime matrixType(T)) {
            else => return T.Numeric,
            .numeric => return T,
        },
        .array => switch (comptime arrayType(T)) {
            else => return T.Numeric,
            .numeric => return T,
        },
        .poly => switch (comptime polyType(T)) {
            else => return T.Numeric,
            .numeric => return T,
        },
    }
}

pub fn layoutOf(comptime T: type) ?matrix.Layout {
    if (comptime !isSupportedType(T))
        @compileError("zsl.meta.layoutOf: " ++ @typeName(T) ++ " is not a supported type");

    switch (comptime domain(T)) {
        .matrix => return T.storage_layout,
        else => return null,
    }
}

pub fn uploOf(comptime T: type) ?matrix.Uplo {
    if (comptime !isSupportedType(T))
        @compileError("zsl.meta.uploOf: " ++ @typeName(T) ++ " is not a supported type");

    switch (comptime domain(T)) {
        .matrix => switch (comptime matrixType(T)) {
            else => return T.storage_uplo,
            .numeric => unreachable,
        },
        else => @compileError("zsl.meta.uploOf: T must be a matrix type, got " ++ @typeName(T)),
    }
}

pub fn diagOf(comptime T: type) ?matrix.Diag {
    if (comptime !isSupportedType(T))
        @compileError("zsl.meta.diagOf: " ++ @typeName(T) ++ " is not a supported type");

    switch (comptime domain(T)) {
        .matrix => switch (comptime matrixType(T)) {
            else => return T.storage_diag,
            .numeric => unreachable,
        },
        else => @compileError("zsl.meta.diagOf: T must be a matrix type, got " ++ @typeName(T)),
    }
}

pub fn hasBoolDecl(comptime T: type, comptime name: []const u8) bool {
    comptime if (!@hasDecl(T, name))
        return false;

    const DeclType = @TypeOf(@field(T, name));
    if (DeclType != bool)
        @compileError("zsl.meta.hasBoolDecl: declaration '" ++ name ++ "' in " ++ @typeName(T) ++ " must be of bool type, got " ++ @typeName(DeclType));

    return @field(T, name);
}

/// Returns the return type of a function when called with the given input
/// types. If the return type does not depend on the input types, it is returned
/// directly.
///
/// ## Arguments
/// * `func` (`comptime anytype`): The function to get the return type of.
/// * `input_types` (`comptime []const type`): The types of the inputs to the
///   function, used to determine the return type for functions with inferred
///   return types. If a parameter in the function type is of type `type`, the
///   corresponding input should be passed directly as the parameter type. For
///   instance, for a function `fn (..., T: type, ...) ...`, `input_types`
///   should be `&.{..., T, ...}` instead of `&.{..., type, ...}`.
///
/// ## Returns
/// `type`: The return type of the function when called with the given input
/// types.
pub fn ReturnTypeFromInputs(
    comptime func: anytype,
    comptime input_types: []const type,
) type {
    const func_params = @typeInfo(@TypeOf(func)).@"fn".param_types;

    // Correct the input types:
    // - If a parameter in the function type is generic, keep the input type as is without any checks, since it can be any type
    // - If a parameter in the function type is of type `type`, keep `type`
    // - If a parameter in the function type is optional, keep non-optional type
    comptime var corrected_input_types: [input_types.len]type = undefined;
    inline for (func_params, 0..) |func_param, i| {
        if (func_param == null) { // generic parameter
            corrected_input_types[i] = input_types[i];
            continue;
        }

        const info_param = @typeInfo(func_param.?);
        if (func_param.? == type) {
            corrected_input_types[i] = type;
        } else if (info_param == .optional) {
            if (info_param.optional.child == type)
                corrected_input_types[i] = type;

            if (info_param.optional.child != input_types[i])
                @compileError("zsl.meta.ReturnTypeFromInputs: input type " ++ @typeName(input_types[i]) ++ " does not match the non-optional type " ++ @typeName(info_param.optional.child) ++ " of the corresponding parameter in the function type");

            corrected_input_types[i] = input_types[i];
        } else {
            if (func_param.? != input_types[i])
                @compileError("zsl.meta.ReturnTypeFromInputs: input type " ++ @typeName(input_types[i]) ++ " does not match the type " ++ @typeName(func_param.?) ++ " of the corresponding parameter in the function type");

            corrected_input_types[i] = input_types[i];
        }
    }

    // Generate the inputs to pass to the function based on the corrected input types:
    // - If a parameter in the function type is of type `type`, pass the input type directly
    // - If a parameter in the function type is of type `std.mem.Allocator`, pass the `useless_allocator`
    // - Otherwise, pass an empty value of the corresponding input type
    comptime var inputs: @Tuple(&corrected_input_types) = undefined;
    inline for (func_params, input_types, 0..) |func_param, input_type, i| {
        inputs[i] = if (comptime func_param == type)
            input_type // The type is passed directly
        else if (comptime input_type == std.mem.Allocator)
            useless_allocator
        else
            undefined;
    }

    switch (comptime input_types.len) {
        0 => return @TypeOf(func()),
        1 => return @TypeOf(func(inputs[0])),
        2 => return @TypeOf(func(inputs[0], inputs[1])),
        3 => return @TypeOf(func(inputs[0], inputs[1], inputs[2])),
        4 => return @TypeOf(func(inputs[0], inputs[1], inputs[2], inputs[3])),
        5 => return @TypeOf(func(inputs[0], inputs[1], inputs[2], inputs[3], inputs[4])),
        else => @compileError("zsl.meta.ReturnTypeFromInputs: functions with more than 5 parameters are not supported"),
    }
}

/// Checks if the type `T` has a method with the given name and type. `anytype`
/// parameters are counted as matching any type.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
/// * `method_name` (`comptime []const u8`): The name of the method to check.
/// * `method_type` (`comptime type`): The expected type of the method,
///   including parameters and return type. Must not include the allocator
///   parameter for allocated types, and the return type must not be an error
///   union.
/// * `input_types` (`comptime []const type`): The types of the inputs to the
///   method, used to determine the return type for methods with inferred return
///   types. If a parameter in `method_type` is of type `type`, the
///   corresponding type in `input_types` should be the input type for that
///   parameter.
///
/// ## Returns
/// `bool`: `true` if the method exists and has the correct type, `false`
/// otherwise.
pub fn hasMethod(
    comptime T: type,
    comptime method_name: []const u8,
    comptime method_type: type,
    comptime input_types: []const type,
) bool {
    if (comptime !isSupportedType(T))
        @compileError("zsl.meta.hasMethod: " ++ @typeName(T) ++ " is not a supported type");

    if (comptime !@hasDecl(T, method_name))
        return false;

    // Test that the method has the correct type
    const info_spec = @typeInfo(method_type);
    if (comptime info_spec != .@"fn")
        @compileError("zsl.meta.hasMethod: method_type must be a function type");

    const info_method = @typeInfo(@TypeOf(@field(T, method_name)));
    if (comptime info_method != .@"fn")
        return false;

    const spec_params = info_spec.@"fn".param_types;
    comptime var spec_return = info_spec.@"fn".return_type.?;
    const method_params = info_method.@"fn".param_types;
    comptime var method_return = info_method.@"fn".return_type orelse
        ReturnTypeFromInputs(@field(T, method_name), input_types);

    switch (comptime domain(T)) {
        .numeric => {
            if (method_params.len != spec_params.len)
                return false;

            // Check parameter types
            inline for (spec_params, method_params) |spec_param, method_param| {
                if (comptime spec_param == null or method_param == null) // generic parameters
                    continue;

                if (comptime spec_param.? == type)
                    continue; // The parameter type is `type`, so it matches any type

                if (comptime spec_param.? != method_param.?)
                    return false;
            }

            // Check return type
            const spec_return_info = @typeInfo(spec_return);
            const method_return_info = @typeInfo(method_return);
            if (comptime spec_return_info == .error_union) {
                if (method_return_info != .error_union)
                    return false;

                spec_return = spec_return_info.error_union.payload;
                method_return = method_return_info.error_union.payload;
            }

            if (comptime spec_return != method_return)
                return false;

            return true;
        },
        else => @compileError("zsl.meta.hasMethod: only implemented for numeric types so far"),
    }
}

/// Checks, in order, if any of the types in `types` has a method with the given
/// name and type. `anytype` parameters are counted as matching any type.
///
/// ## Arguments
/// * `types` (`comptime []const type`): The types to check.
/// * `method_name` (`comptime []const u8`): The name of the method to check.
/// * `method_type` (`comptime type`): The expected type of the method,
///   including parameters and return type. Must not include the allocator
///   parameter for allocated types, and the return type must not be an error
///   union.
/// * `input_types` (`comptime []const type`): The types of the inputs to the
///   method, used to determine the return type for methods with inferred return
///   types. If a parameter in `method_type` is of type `type`, the
///   corresponding type in `input_types` should be the input type for that
///   parameter.
///
/// ## Returns
/// `?type`: The first type in `types` that has the method with the correct
/// type, or `null` if no type has the method.
pub fn anyHasMethod(
    comptime types: []const type,
    comptime method_name: []const u8,
    comptime method_type: type,
    comptime input_types: []const type,
) ?type {
    inline for (types) |T| {
        if (hasMethod(T, method_name, method_type, input_types))
            return T;
    }

    return null;
}

pub fn structToArrayOfTypes(comptime Struct: type) [@typeInfo(Struct).@"struct".field_types.len]type {
    const info = @typeInfo(Struct);

    if (info != .@"struct")
        @compileError("zsl.meta.structToArrayOfTypes: Struct must be a struct type");

    return info.@"struct".field_types[0..info.@"struct".field_types.len].*;
}
