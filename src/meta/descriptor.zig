/// The declaration name of descriptors.
pub const decl_name = "_descriptor";

/// Returns `true` if `T` is one of zsl's own types, i.e., it declares a
/// descriptor, of any domain.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
///
/// ## Returns
/// `bool`: `true` if `T` is one of zsl's own types, `false` otherwise.
pub fn declares(comptime T: type) bool {
    return comptime switch (@typeInfo(T)) {
        .@"struct", .@"union", .@"enum", .@"opaque" => @hasDecl(T, decl_name),
        else => false,
    };
}

/// Returns the descriptor of `T` if it is a `D` (the `Descriptor` type of a
/// domain), or `null` if `T` declares no descriptor or one of another domain.
///
/// ## Arguments
/// * `T` (`comptime type`): The type to classify.
/// * `D` (`comptime type`): The descriptor type, for example
///   `matrix.Descriptor`.
///
/// ## Returns
/// `?D`: The descriptor.
pub fn get(comptime T: type, comptime D: type) ?D {
    return comptime switch (@typeInfo(T)) {
        .@"struct", .@"union", .@"enum", .@"opaque" => if (@hasDecl(T, decl_name) and @TypeOf(@field(T, decl_name)) == D)
            @field(T, decl_name)
        else
            null,
        else => null,
    };
}
