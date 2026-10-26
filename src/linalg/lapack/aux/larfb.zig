const meta = @import("../../../meta.zig");

const numeric = @import("../../../numeric.zig");
const matrix = @import("../../../matrix.zig");

const linalg = @import("../../../linalg.zig");

const utils = @import("../utils.zig");

/// Applies a block reflector `H`, or its conjugate transpose `Hᴴ`, to an
/// `m × n` matrix `C`, from either the left or the right.
///
/// `H = 𝕀 - V T Vᴴ` if `storev` is `columnwise`, or `H = 𝕀 - Vᴴ T V` if
/// `storev` is `rowwise`, where `T` is the triangular factor computed by
/// `linalg.lapack.larft`.
///
/// ## Signature
/// ```zig
/// linalg.lapack.larfb(layout: matrix.Layout, side: linalg.blas.Side, trans: linalg.blas.Transpose, direct: linalg.lapack.Direction, storev: linalg.lapack.Storage, m: usize, n: usize, k: usize, v: [*]const V, ldv: usize, t: [*]const T, ldt: usize, c: [*]C, ldc: usize, work: [*]W, ldwork: usize) !void
/// ```
///
/// ## Arguments
/// * `layout` (`matrix.Layout`): Specifies whether two-dimensional array
///   storage is col-major or row-major.
/// * `side` (`linalg.blas.Side`): Specifies whether the block reflector is
///   applied from the left or the right:
///   * `left`: `C = H C` or `C = Hᴴ C`.
///   * `right`: `C = C H` or `C = C Hᴴ`.
/// * `trans` (`linalg.blas.Transpose`): Specifies whether `H` (`no_trans`) or
///   `Hᴴ` (`conj_trans`) is applied.
/// * `direct` (`linalg.lapack.Direction`): Specifies how `H` is formed from a
///   product of elementary reflectors:
///   * `forward`: `H = H₁ H₂ ⋯ Hₖ`.
///   * `backward`: `H = Hₖ ⋯ H₂ H₁`.
/// * `storev` (`linalg.lapack.Storage`): Specifies how the vectors which define
///   the elementary reflectors are stored (see `linalg.lapack.larft`).
/// * `m` (`usize`): Specifies the number of rows of the matrix `C`.
/// * `n` (`usize`): Specifies the number of columns of the matrix `C`.
/// * `k` (`usize`): Specifies the order of `T`, i.e., the number of elementary
///   reflectors whose product defines `H`.
/// * `v` (`anytype`): Many-item pointer containing the vectors which define
///   the elementary reflectors (an `m × k` matrix when `storev` is
///   `columnwise` and `side` is `left`, `n × k` when `columnwise` and `right`,
///   `k × m` when `rowwise` and `left`, and `k × n` when `rowwise` and
///   `right`).
/// * `ldv` (`usize`): Specifies the leading dimension of `v`.
/// * `t` (`anytype`): Many-item pointer, the `k × k` triangular factor `T` of
///   the block reflector.
/// * `ldt` (`usize`): Specifies the leading dimension of `t`. Must be greater
///   than or equal to `k`.
/// * `c` (`anytype`): Mutable many-item pointer, the `m × n` matrix `C`. On
///   exit, `C` is overwritten by `H C`, `Hᴴ C`, `C H` or `C Hᴴ`.
/// * `ldc` (`usize`): Specifies the leading dimension of `c`.
/// * `work` (`anytype`): Mutable many-item pointer, workspace of size at least
///   `ldwork * k` (col-major) holding an `n × k` matrix if `side` is `left`, or
///   an `m × k` matrix if `side` is `right`.
/// * `ldwork` (`usize`): Specifies the leading dimension of `work`.
///
/// ## Returns
/// `void`
pub fn larfb(
    layout: matrix.Layout,
    side: linalg.blas.Side,
    trans: linalg.blas.Transpose,
    direct: linalg.lapack.Direction,
    storev: linalg.lapack.Storage,
    m: usize,
    n: usize,
    k: usize,
    v: anytype,
    ldv: usize,
    t: anytype,
    ldt: usize,
    c: anytype,
    ldc: usize,
    work: anytype,
    ldwork: usize,
) !void {
    const V: type = @TypeOf(v);
    const T: type = @TypeOf(t);
    const C: type = @TypeOf(c);
    const W: type = @TypeOf(work);

    comptime if (!meta.isManyItemPointer(V) or !meta.isNumeric(meta.Child(V)) or
        !meta.isManyItemPointer(T) or !meta.isNumeric(meta.Child(T)) or
        !meta.isManyItemPointer(C) or meta.isConstPointer(C) or !meta.isNumeric(meta.Child(C)) or
        !meta.isManyItemPointer(W) or meta.isConstPointer(W) or !meta.isNumeric(meta.Child(W)))
        @compileError("zsl.linalg.lapack.larfb: v and t must be many-item pointers to numerics, and c and work must be mutable many-item pointers to numerics, got \n\tv: " ++ @typeName(V) ++ "\n\tt: " ++ @typeName(T) ++ "\n\tc: " ++ @typeName(C) ++ "\n\twork: " ++ @typeName(W) ++ "\n");

    // Quick return if possible.
    if (m == 0 or n == 0)
        return;

    if (storev == .columnwise) {
        if (direct == .forward) {
            // Let v = ( v1 )    (first k rows)
            //         ( v2 )
            // where v1 is unit lower triangular.
            if (side == .left) {
                // Form h * c or h**h * c where c = ( c1 )
                //                                  ( c2 )

                // w := c**h * v = (c1**h * v1 + c2**h * v2) (stored in work)

                // w := c1**h
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        n,
                        c + utils.index(layout, j, 0, ldc),
                        utils.row_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;

                    linalg.lapack.lacgv(
                        n,
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v1
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .no_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (m > k) {
                    // w := w + c2**h *v2
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .no_trans,
                        n,
                        k,
                        m - k,
                        1,
                        c + utils.index(layout, k, 0, ldc),
                        ldc,
                        v + utils.index(layout, k, 0, ldv),
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t**h or w * t
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    trans.reverse(),
                    .non_unit,
                    n,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - v * w**h
                if (m > k) {
                    // c2 := c2 - v2 * w**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m - k,
                        n,
                        k,
                        -1,
                        v + utils.index(layout, k, 0, ldv),
                        ldv,
                        work,
                        ldwork,
                        1,
                        c + utils.index(layout, k, 0, ldc),
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v1**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .conj_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c1 := c1 - w**h
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < n) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, j, i, ldc)],
                            c[utils.index(layout, j, i, ldc)],
                            numeric.conj(work[utils.index(layout, i, j, ldwork)]),
                        );
                    }
                }
            } else {
                // Form c * h or c * h**h where c = ( c1 c2 )

                // w := c * v = (c1*v1 + c2*v2) (stored in work)

                // w := c1
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        m,
                        c + utils.index(layout, 0, j, ldc),
                        utils.col_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v1
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .no_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (n > k) {
                    // w := w + c2 * v2
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .no_trans,
                        m,
                        k,
                        n - k,
                        1,
                        c + utils.index(layout, 0, k, ldc),
                        ldc,
                        v + utils.index(layout, k, 0, ldv),
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t or w * t**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    trans,
                    .non_unit,
                    m,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - w * v**h
                if (n > k) {
                    // c2 := c2 - w * v2**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m,
                        n - k,
                        k,
                        -1,
                        work,
                        ldwork,
                        v + utils.index(layout, k, 0, ldv),
                        ldv,
                        1,
                        c + utils.index(layout, 0, k, ldc),
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v1**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .conj_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c1 := c1 - w
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < m) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, i, j, ldc)],
                            c[utils.index(layout, i, j, ldc)],
                            work[utils.index(layout, i, j, ldwork)],
                        );
                    }
                }
            }
        } else {
            // Let v = ( v1 )
            //         ( v2 )    (last k rows)
            // where v2 is unit upper triangular.
            if (side == .left) {
                // Form h * c or h**h * c where c = ( c1 )
                //                                  ( c2 )

                // w := c**h * v = (c1**h * v1 + c2**h * v2) (stored in work)

                // w := c2**h
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        n,
                        c + utils.index(layout, m - k + j, 0, ldc),
                        utils.row_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;

                    linalg.lapack.lacgv(
                        n,
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v2
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .no_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v + utils.index(layout, m - k, 0, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (m > k) {
                    // w := w + c1**h * v1
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .no_trans,
                        n,
                        k,
                        m - k,
                        1,
                        c,
                        ldc,
                        v,
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t**h or w * t
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    trans.reverse(),
                    .non_unit,
                    n,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - v * w**h
                if (m > k) {
                    // c1 := c1 - v1 * w**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m - k,
                        n,
                        k,
                        -1,
                        v,
                        ldv,
                        work,
                        ldwork,
                        1,
                        c,
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v2**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .conj_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v + utils.index(layout, m - k, 0, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c2 := c2 - w**h
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < n) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, m - k + j, i, ldc)],
                            c[utils.index(layout, m - k + j, i, ldc)],
                            numeric.conj(work[utils.index(layout, i, j, ldwork)]),
                        );
                    }
                }
            } else {
                // Form c * h or c * h**h where c = ( c1 c2 )

                // w := c * v = (c1*v1 + c2*v2) (stored in work)

                // w := c2
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        m,
                        c + utils.index(layout, 0, n - k + j, ldc),
                        utils.col_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v2
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .no_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v + utils.index(layout, n - k, 0, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (n > k) {
                    // w := w + c1 * v1
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .no_trans,
                        m,
                        k,
                        n - k,
                        1,
                        c,
                        ldc,
                        v,
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t or w * t**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    trans,
                    .non_unit,
                    m,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - w * v**h
                if (n > k) {
                    // c1 := c1 - w * v1**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m,
                        n - k,
                        k,
                        -1,
                        work,
                        ldwork,
                        v,
                        ldv,
                        1,
                        c,
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v2**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .conj_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v + utils.index(layout, n - k, 0, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c2 := c2 - w
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < m) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, i, n - k + j, ldc)],
                            c[utils.index(layout, i, n - k + j, ldc)],
                            work[utils.index(layout, i, j, ldwork)],
                        );
                    }
                }
            }
        }
    } else {
        if (direct == .forward) {
            // Let v = ( v1 v2 )    (v1: first k columns)
            // where v1 is unit upper triangular.
            if (side == .left) {
                // Form h * c or h**h * c where c = ( c1 )
                //                                  ( c2 )

                // w := c**h * v**h = (c1**h * v1**h + c2**h * v2**h) (stored in work)

                // w := c1**h
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        n,
                        c + utils.index(layout, j, 0, ldc),
                        utils.row_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;

                    linalg.lapack.lacgv(
                        n,
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v1**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .conj_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (m > k) {
                    // w := w + c2**h * v2**h
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .conj_trans,
                        n,
                        k,
                        m - k,
                        1,
                        c + utils.index(layout, k, 0, ldc),
                        ldc,
                        v + utils.index(layout, 0, k, ldv),
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t**h or w * t
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    trans.reverse(),
                    .non_unit,
                    n,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - v**h * w**h
                if (m > k) {
                    // c2 := c2 - v2**h * w**h
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .conj_trans,
                        m - k,
                        n,
                        k,
                        -1,
                        v + utils.index(layout, 0, k, ldv),
                        ldv,
                        work,
                        ldwork,
                        1,
                        c + utils.index(layout, k, 0, ldc),
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v1
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .no_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c1 := c1 - w**h
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < n) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, j, i, ldc)],
                            c[utils.index(layout, j, i, ldc)],
                            numeric.conj(work[utils.index(layout, i, j, ldwork)]),
                        );
                    }
                }
            } else {
                // Form c * h or c * h**h where c = ( c1 c2 )

                // w := c * v**h = (c1*v1**h + c2*v2**h) (stored in work)

                // w := c1
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        m,
                        c + utils.index(layout, 0, j, ldc),
                        utils.col_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v1**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .conj_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (n > k) {
                    // w := w + c2 * v2**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m,
                        k,
                        n - k,
                        1,
                        c + utils.index(layout, 0, k, ldc),
                        ldc,
                        v + utils.index(layout, 0, k, ldv),
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t or w * t**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    trans,
                    .non_unit,
                    m,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - w * v
                if (n > k) {
                    // c2 := c2 - w * v2
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .no_trans,
                        m,
                        n - k,
                        k,
                        -1,
                        work,
                        ldwork,
                        v + utils.index(layout, 0, k, ldv),
                        ldv,
                        1,
                        c + utils.index(layout, 0, k, ldc),
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v1
                linalg.blas.trmm(
                    layout,
                    .right,
                    .upper,
                    .no_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v,
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c1 := c1 - w
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < m) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, i, j, ldc)],
                            c[utils.index(layout, i, j, ldc)],
                            work[utils.index(layout, i, j, ldwork)],
                        );
                    }
                }
            }
        } else {
            // Let v = ( v1 v2 )    (v2: last k columns)
            // where v2 is unit lower triangular.
            if (side == .left) {
                // Form h * c or h**h * c where c = ( c1 )
                //                                  ( c2 )

                // w := c**h * v**h = (c1**h * v1**h + c2**h * v2**h) (stored in work)

                // w := c2**h
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        n,
                        c + utils.index(layout, m - k + j, 0, ldc),
                        utils.row_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;

                    linalg.lapack.lacgv(
                        n,
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v2**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .conj_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v + utils.index(layout, 0, m - k, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (m > k) {
                    // w := w + c1**h * v1**h
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .conj_trans,
                        n,
                        k,
                        m - k,
                        1,
                        c,
                        ldc,
                        v,
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t**h or w * t
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    trans.reverse(),
                    .non_unit,
                    n,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - v**h * w**h
                if (m > k) {
                    // c1 := c1 - v1**h * w**h
                    linalg.blas.gemm(
                        layout,
                        .conj_trans,
                        .conj_trans,
                        m - k,
                        n,
                        k,
                        -1,
                        v,
                        ldv,
                        work,
                        ldwork,
                        1,
                        c,
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v2
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .no_trans,
                    .unit,
                    n,
                    k,
                    1,
                    v + utils.index(layout, 0, m - k, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c2 := c2 - w**h
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < n) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, m - k + j, i, ldc)],
                            c[utils.index(layout, m - k + j, i, ldc)],
                            numeric.conj(work[utils.index(layout, i, j, ldwork)]),
                        );
                    }
                }
            } else {
                // Form c * h or c * h**h where c = ( c1 c2 )

                // w := c * v**h = (c1*v1**h + c2*v2**h) (stored in work)

                // w := c2
                var j: usize = 0;
                while (j < k) : (j += 1) {
                    linalg.blas.copy(
                        m,
                        c + utils.index(layout, 0, n - k + j, ldc),
                        utils.col_inc(layout, ldc),
                        work + utils.index(layout, 0, j, ldwork),
                        utils.col_inc(layout, ldwork),
                    ) catch unreachable;
                }

                // w := w * v2**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .conj_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v + utils.index(layout, 0, n - k, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                if (n > k) {
                    // w := w + c1 * v1**h
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .conj_trans,
                        m,
                        k,
                        n - k,
                        1,
                        c,
                        ldc,
                        v,
                        ldv,
                        1,
                        work,
                        ldwork,
                    ) catch unreachable;
                }

                // w := w * t or w * t**h
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    trans,
                    .non_unit,
                    m,
                    k,
                    1,
                    t,
                    ldt,
                    work,
                    ldwork,
                ) catch unreachable;

                // c := c - w * v
                if (n > k) {
                    // c1 := c1 - w * v1
                    linalg.blas.gemm(
                        layout,
                        .no_trans,
                        .no_trans,
                        m,
                        n - k,
                        k,
                        -1,
                        work,
                        ldwork,
                        v,
                        ldv,
                        1,
                        c,
                        ldc,
                    ) catch unreachable;
                }

                // w := w * v2
                linalg.blas.trmm(
                    layout,
                    .right,
                    .lower,
                    .no_trans,
                    .unit,
                    m,
                    k,
                    1,
                    v + utils.index(layout, 0, n - k, ldv),
                    ldv,
                    work,
                    ldwork,
                ) catch unreachable;

                // c1 := c1 - w
                j = 0;
                while (j < k) : (j += 1) {
                    var i: usize = 0;
                    while (i < m) : (i += 1) {
                        numeric.subInto(
                            &c[utils.index(layout, i, n - k + j, ldc)],
                            c[utils.index(layout, i, n - k + j, ldc)],
                            work[utils.index(layout, i, j, ldwork)],
                        );
                    }
                }
            }
        }
    }

    return;
}
