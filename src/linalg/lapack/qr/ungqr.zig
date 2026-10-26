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
/// as returned by `linalg.lapack.geqrf`. This is the blocked algorithm, which
/// falls back to `linalg.lapack.ung2r` for small problems or when `lwork` is
/// too small for blocking. For real numerics it computes the same as LAPACK's
/// `orgqr`, and for complex numerics the same as `ungqr`.
///
/// ## Signature
/// ```zig
/// linalg.lapack.ungqr(layout: matrix.Layout, m: usize, n: usize, k: usize, a: [*]A, lda: usize, tau: [*]const Ta, work: [*]W, lwork: usize) !void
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
/// * `work` (`anytype`): Mutable many-item pointer, size at least `lwork`.
/// * `lwork` (`usize`): Size of `work`. Must be at least `max(1, n)`; for best
///   performance it should be at least `n * linalg.lapack.block_size`.
///
/// ## Returns
/// `void`
///
/// ## Errors
/// * `linalg.lapack.Error.InvalidArgument`: If `n > m`, `k > n`, `lda` is too
///   small or `lwork < max(1, n)`.
pub fn ungqr(
    layout: matrix.Layout,
    m: usize,
    n: usize,
    k: usize,
    a: anytype,
    lda: usize,
    tau: anytype,
    work: anytype,
    lwork: usize,
) !void {
    const A: type = @TypeOf(a);
    const Ta: type = @TypeOf(tau);

    comptime if (!meta.isManyItemPointer(A) or meta.isConstPointer(A) or !meta.isNumeric(meta.Child(A)) or
        !meta.isManyItemPointer(Ta) or !meta.isNumeric(meta.Child(Ta)))
        @compileError("zsl.linalg.lapack.ungqr: a must be a mutable many-item pointer to numerics, and tau must be a many-item pointer to numerics, got \n\ta: " ++ @typeName(A) ++ "\n\ttau: " ++ @typeName(Ta) ++ "\n");

    if (n > m or k > n or lda < numeric.max(1, if (layout == .col_major) m else n) or lwork < numeric.max(1, n))
        return linalg.lapack.Error.InvalidArgument;

    if (n == 0)
        return;

    var nb: usize = linalg.lapack.block_size;
    var ldwork: usize = 0;
    if (nb > 1 and nb < k and linalg.lapack.crossover < k) {
        // Reduce the block size if the workspace is too small. In row-major
        // layout the workspace is stored as an `n × nb` matrix with leading
        // dimension `nb`.
        ldwork = if (layout == .col_major) n else nb;
        if (lwork < n * nb) {
            nb = lwork / n;
            ldwork = if (layout == .col_major) n else nb;
        }
    }

    var ki: usize = 0;
    var kk: usize = 0;
    const blocked = nb >= 2 and nb < k and linalg.lapack.crossover < k;
    if (blocked) {
        // The first `kk` columns are handled by the blocked method, and the
        // last block by the unblocked one.
        ki = ((k - linalg.lapack.crossover - 1) / nb) * nb;
        kk = numeric.min(k, ki + nb);

        // Set `A[0..kk, kk..n]` to zero.
        for (kk..n) |j| {
            for (0..kk) |i| {
                numeric.set(&a[utils.index(layout, i, j, lda)], 0);
            }
        }
    }

    // Use unblocked code for the last or only block.
    if (kk < n) {
        linalg.lapack.ung2r(
            layout,
            m - kk,
            n - kk,
            k - kk,
            a + utils.index(layout, kk, kk, lda),
            lda,
            tau + kk,
            work,
        ) catch unreachable;
    }

    if (kk > 0) {
        // Use blocked code.
        var i: usize = ki + nb;
        while (i >= nb) {
            i -= nb;

            const ib: usize = numeric.min(k - i, nb);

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

                // Apply `H` to `A[i..m, i + ib..n]` from the left.
                linalg.lapack.larfb(
                    layout,
                    .left,
                    .no_trans,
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

            // Apply `H` to rows `i..m` of the current block.
            linalg.lapack.ung2r(
                layout,
                m - i,
                ib,
                ib,
                a + utils.index(layout, i, i, lda),
                lda,
                tau + i,
                work,
            ) catch unreachable;

            // Set rows `0..i` of the current block to zero.
            for (i..i + ib) |j| {
                for (0..i) |l| {
                    numeric.set(&a[utils.index(layout, l, j, lda)], 0);
                }
            }
        }
    }
}
