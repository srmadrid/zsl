const meta = @import("../../../meta.zig");

const numeric = @import("../../../numeric.zig");
const matrix = @import("../../../matrix.zig");

const linalg = @import("../../../linalg.zig");

const utils = @import("../utils.zig");

/// Computes the QR factorization of a general matrix, defined as:
///
/// ```zig
/// A = Q R,
/// ```
///
/// where `A` is an `m × n` matrix, `Q` is an `m × m` unitary matrix, and `R` is
/// an `m × n` upper triangular matrix. This is the blocked algorithm, which
/// falls back to `linalg.lapack.geqr2` for small problems or when `lwork` is
/// too small for blocking.
///
/// The function does not form the matrix `Q` explicitly. Instead, `Q` is
/// represented as a product of `min(m, n)` elementary reflectors:
///
/// ```zig
/// Q = H₁ H₂ ⋯ Hₖ,
/// ```
///
/// where `k = min(m, n)`. Each `Hᵢ` has the form
///
/// ```zig
/// Hᵢ = 𝕀 − τ v vᴴ,
/// ```
///
/// where `τ` is a numeric stored in `tau[i]`, and `v` is a vector with
/// `v[0..i] = 0` and `vᵢ = 1`. On return, `v[i + 1..m]` is stored in
/// `a[i + 1..m, i]`. Use `linalg.lapack.ungqr` to form `Q`.
///
/// ## Signature
/// ```zig
/// linalg.lapack.geqrf(layout: matrix.Layout, m: usize, n: usize, a: [*]A, lda: usize, tau: [*]Ta, work: [*]W, lwork: usize) !void
/// ```
///
/// ## Arguments
/// * `layout` (`matrix.Layout`): Specifies whether two-dimensional array
///   storage is col-major or row-major.
/// * `m` (`usize`): Specifies the number of rows of the matrix `A`.
/// * `n` (`usize`): Specifies the number of columns of the matrix `A`.
/// * `a` (`anytype`): Mutable many-item pointer, size at least `lda * n` when
///   `layout` is `col_major`, or `lda * m` when `layout` is `row_major`.
/// * `lda` (`usize`): Specifies the leading dimension of `a`. Must be greater
///   than or equal to `max(1, m)` when `layout` is `col_major`, or `max(1, n)`
///   when `layout` is `row_major`.
/// * `tau` (`anytype`): Mutable many-item pointer, size at least
///   `max(1, min(m, n))`.
/// * `work` (`anytype`): Mutable many-item pointer, size at least `lwork`.
/// * `lwork` (`usize`): Size of `work`. Must be at least `max(1, n)`; for best
///   performance it should be at least `n * linalg.lapack.block_size`.
///
/// ## Returns
/// `void`
///
/// ## Errors
/// * `linalg.lapack.Error.InvalidArgument`: If `lda` is too small or
///   `lwork < max(1, n)`.
pub fn geqrf(
    layout: matrix.Layout,
    m: usize,
    n: usize,
    a: anytype,
    lda: usize,
    tau: anytype,
    work: anytype,
    lwork: usize,
) !void {
    const A: type = @TypeOf(a);
    const Ta: type = @TypeOf(tau);

    comptime if (!meta.isManyItemPointer(A) or meta.isConstPointer(A) or !meta.isNumeric(meta.Child(A)) or
        !meta.isManyItemPointer(Ta) or meta.isConstPointer(Ta) or !meta.isNumeric(meta.Child(Ta)))
        @compileError("zsl.linalg.lapack.geqrf: a and tau must be mutable many-item pointers to numerics, got \n\ta: " ++ @typeName(A) ++ "\n\ttau: " ++ @typeName(Ta) ++ "\n");

    if (lda < numeric.max(1, if (layout == .col_major) m else n) or lwork < numeric.max(1, n))
        return linalg.lapack.Error.InvalidArgument;

    const k: usize = numeric.min(m, n);
    if (k == 0)
        return;

    var nb: usize = linalg.lapack.block_size;
    var ldwork: usize = 0;
    if (nb > 1 and nb < k and linalg.lapack.crossover < k) {
        // Reduce the block size if the workspace is too small. In row-major
        // layout the workspace is stored as an `n × nb` matrix with leading
        // dimension `nb`.
        if (lwork < n * nb)
            nb = lwork / n;

        ldwork = if (layout == .col_major) n else nb;
    }

    var i: usize = 0;
    if (nb >= 2 and nb < k and linalg.lapack.crossover < k) {
        // Use blocked code initially.
        while (i + linalg.lapack.crossover < k) : (i += nb) {
            const ib: usize = numeric.min(k - i, nb);

            // Compute the QR factorization of the current block
            // `A[i..m, i..i + ib]`.
            linalg.lapack.geqr2(
                layout,
                m - i,
                ib,
                a + utils.index(layout, i, i, lda),
                lda,
                tau + i,
                work,
            ) catch unreachable;

            if (i + ib < n) {
                // Form the triangular factor of the block reflector
                // `H = Hᵢ Hᵢ₊₁ ⋯ Hᵢ₊ᵢᵦ₋₁`.
                linalg.lapack.larft(
                    layout,
                    .forward,
                    .columnwise,
                    m - i,
                    ib,
                    a + utils.index(layout, i, i, lda),
                    lda,
                    tau + i,
                    work,
                    ldwork,
                ) catch unreachable;

                // Apply `Hᴴ` to `A[i..m, i + ib..n]` from the left.
                linalg.lapack.larfb(
                    layout,
                    .left,
                    .conj_trans,
                    .forward,
                    .columnwise,
                    m - i,
                    n - i - ib,
                    ib,
                    a + utils.index(layout, i, i, lda),
                    lda,
                    work,
                    ldwork,
                    a + utils.index(layout, i, i + ib, lda),
                    lda,
                    work + utils.index(layout, ib, 0, ldwork),
                    ldwork,
                ) catch unreachable;
            }
        }
    }

    // Use unblocked code to factor the last or only block.
    if (i < k) {
        linalg.lapack.geqr2(
            layout,
            m - i,
            n - i,
            a + utils.index(layout, i, i, lda),
            lda,
            tau + i,
            work,
        ) catch unreachable;
    }
}
