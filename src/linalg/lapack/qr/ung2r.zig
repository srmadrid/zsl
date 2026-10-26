const meta = @import("../../../meta.zig");

const numeric = @import("../../../numeric.zig");
const matrix = @import("../../../matrix.zig");

const linalg = @import("../../../linalg.zig");

const utils = @import("../utils.zig");

/// Generates an `m × n` matrix `Q` with orthonormal columns, which is defined
/// as the first `n` columns of a product of `k` elementary reflectors of order
/// `m`:
///
/// ```zig
/// Q = H₁ H₂ ⋯ Hₖ,
/// ```
///
/// as returned by `linalg.lapack.geqrf` or `linalg.lapack.geqr2`. This is the
/// unblocked algorithm; for real numerics it computes the same as LAPACK's
/// `org2r`, and for complex numerics the same as `ung2r`.
///
/// ## Signature
/// ```zig
/// linalg.lapack.ung2r(layout: matrix.Layout, m: usize, n: usize, k: usize, a: [*]A, lda: usize, tau: [*]const Ta, work: [*]W) !void
/// ```
///
/// ## Arguments
/// * `layout` (`matrix.Layout`): Specifies whether two-dimensional array
///   storage is col-major or row-major.
/// * `m` (`usize`): Specifies the number of rows of `Q`.
/// * `n` (`usize`): Specifies the number of columns of `Q`. Must satisfy
///   `n ≤ m`.
/// * `k` (`usize`): Specifies the number of elementary reflectors whose
///   product defines `Q`. Must satisfy `k ≤ n`.
/// * `a` (`anytype`): Mutable many-item pointer, size at least `lda * n` when
///   `layout` is `col_major`, or `lda * m` when `layout` is `row_major`. On
///   entry, the `i`-th column must contain the vector which defines the
///   elementary reflector `Hᵢ`, as returned by `linalg.lapack.geqrf`. On exit,
///   contains `Q`.
/// * `lda` (`usize`): Specifies the leading dimension of `a`. Must be greater
///   than or equal to `max(1, m)` when `layout` is `col_major`, or `max(1, n)`
///   when `layout` is `row_major`.
/// * `tau` (`anytype`): Many-item pointer, size at least `k`, containing the
///   scalar factors of the elementary reflectors.
/// * `work` (`anytype`): Mutable many-item pointer, size at least `max(1, n)`.
///
/// ## Returns
/// `void`
///
/// ## Errors
/// * `linalg.lapack.Error.InvalidArgument`: If `n > m`, `k > n`, or `lda` is
///   too small.
pub fn ung2r(
    layout: matrix.Layout,
    m: usize,
    n: usize,
    k: usize,
    a: anytype,
    lda: usize,
    tau: anytype,
    work: anytype,
) !void {
    const A: type = @TypeOf(a);
    const Ta: type = @TypeOf(tau);

    comptime if (!meta.isManyItemPointer(A) or meta.isConstPointer(A) or !meta.isNumeric(meta.Child(A)) or
        !meta.isManyItemPointer(Ta) or !meta.isNumeric(meta.Child(Ta)))
        @compileError("zsl.linalg.lapack.ung2r: a must be a mutable many-item pointer to numerics, and tau must be a many-item pointer to numerics, got \n\ta: " ++ @typeName(A) ++ "\n\ttau: " ++ @typeName(Ta) ++ "\n");

    if (n > m or k > n or lda < numeric.max(1, if (layout == .col_major) m else n))
        return linalg.lapack.Error.InvalidArgument;

    if (n == 0)
        return;

    // Initialise columns `k..n` to columns of the unit matrix.
    for (k..n) |j| {
        for (0..m) |l| {
            numeric.set(&a[utils.index(layout, l, j, lda)], 0);
        }

        numeric.set(&a[utils.index(layout, j, j, lda)], 1);
    }

    var i: usize = k;
    while (i > 0) {
        i -= 1;

        // Apply `Hᵢ` to `A[i..m, i..n]` from the left.
        if (i < n - 1) {
            linalg.lapack.larf1f(
                layout,
                .left,
                m - i,
                n - i - 1,
                a + utils.index(layout, i, i, lda),
                utils.col_ld(layout, lda),
                tau[i],
                a + utils.index(layout, i, i + 1, lda),
                lda,
                work,
            ) catch unreachable;
        }

        if (i < m - 1) {
            linalg.blas.scal(
                m - i - 1,
                numeric.neg(tau[i]),
                a + utils.index(layout, i + 1, i, lda),
                numeric.cast(isize, utils.col_ld(layout, lda)),
            ) catch unreachable;
        }

        numeric.set(&a[utils.index(layout, i, i, lda)], numeric.sub(1, tau[i]));

        // Set `A[0..i, i]` to zero.
        for (0..i) |l| {
            numeric.set(&a[utils.index(layout, l, i, lda)], 0);
        }
    }
}
