//! LU factorization with partial (row) pivoting, `A = P L U`, where `P` is a
//! permutation matrix, `L` is unit lower triangular (trapezoidal if
//! `rows > cols`) and `U` is upper triangular (trapezoidal if `rows < cols`).

pub const Static = @import("plu/static.zig").Static;
pub const Dense = @import("plu/dense.zig").Dense;
// pub const Sparse = @import("plu/sparse.zig");

pub const Factor = @import("plu/ops.zig").Factor;
pub const factor = @import("plu/ops.zig").factor;
pub const factorAlloc = @import("plu/ops.zig").factorAlloc;
pub const factorInto = @import("plu/ops.zig").factorInto;
pub const factorIntoUnchecked = @import("plu/ops.zig").factorIntoUnchecked;
