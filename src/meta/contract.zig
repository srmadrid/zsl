const std = @import("std");

const meta = @import("../meta.zig");

/// What the helpers of a contract need to know about its concept.
pub const Concept = struct {
    /// The declaration name, `zsl_<concept>`.
    decl_name: []const u8,
    /// The concept in messages, with its article (`"a linear operator"`).
    noun: []const u8,
    /// The contract type in messages, around the implementing type
    /// (`.{ "zsl.linalg.Operator(", ", N)" }`).
    declaration: [2][]const u8,
    /// The namespace documenting the contract (`"zsl.linalg.operator"`).
    namespace: []const u8,
    /// A sentence added to the messages about declaring the contract, or `""`.
    note: []const u8 = "",
    /// Whether implementing types are also accepted through pointers.
    pointers: bool = false,
};

/// Returns `true` if `T` is a container type declaring `name`, with a value
/// that is not `{}`.
///
/// A generic type can implement a contract only for some of its parameters by
/// declaring `{}` for the others, since declarations cannot be omitted
/// conditionally:
///
/// ```zig
/// pub const zsl_numeric = if (diag == .non_unit) contract(...) else {};
/// ```
///
/// ## Arguments
/// * `T` (`comptime type`): The type to check.
/// * `name` (`comptime []const u8`): The declaration name, for example
///   `"zsl_numeric"`.
///
/// ## Returns
/// `bool`: `true` if `T` declares `name`, `false` otherwise.
pub fn declares(comptime T: type, comptime name: []const u8) bool {
    return switch (@typeInfo(T)) {
        .@"struct", .@"union", .@"enum", .@"opaque" => @hasDecl(T, name) and @TypeOf(@field(T, name)) != void,
        else => false,
    };
}

/// The type a one-item pointer `A` points to, or `A`.
///
/// ## Arguments
/// * `A` (`comptime type`): The type.
///
/// ## Returns
/// `type`: The type behind `A`.
pub fn Base(comptime A: type) type {
    return switch (@typeInfo(A)) {
        .pointer => |info| if (info.size == .one) info.child else A,
        else => A,
    };
}

/// Returns the value `a` points to, or `a` itself.
///
/// ## Signature
/// ```zig
/// meta.contract.value(a: A) meta.contract.Base(A)
/// ```
///
/// ## Arguments
/// * `a` (`anytype`): A value, or a one-item pointer to one.
///
/// ## Returns
/// `meta.contract.Base(@TypeOf(a))`: The value.
pub fn value(a: anytype) meta.contract.Base(@TypeOf(a)) {
    return if (comptime Base(@TypeOf(a)) != @TypeOf(a)) a.* else a;
}

/// The function type of the function `name` of the contract type `C`.
///
/// ## Arguments
/// * `C` (`comptime type`): The contract type.
/// * `name` (`comptime []const u8`): The field of the function.
///
/// ## Returns
/// `type`: The function type (the child of an optional field).
pub fn Function(comptime C: type, comptime name: []const u8) type {
    const F: type = @FieldType(C, name);
    return switch (@typeInfo(F)) {
        .optional => |info| info.child,
        else => F,
    };
}

/// Stops compilation explaining that `api` needs the function `name` of the
/// contract `C`, which `T` does not provide, spelling the type the function
/// must have.
///
/// ## Arguments
/// * `api` (`comptime []const u8`): The public function that needs the
///   function, for example `"zsl.numeric.sqrt"`.
/// * `T` (`comptime type`): The type implementing the contract.
/// * `C` (`comptime type`): The contract type.
/// * `name` (`comptime []const u8`): The field of `C` that is missing.
/// * `note` (`comptime []const u8`): An extra sentence, or `""`.
///
/// ## Returns
/// `noreturn`: Compilation stops.
pub fn reportMissingFunction(comptime api: []const u8, comptime T: type, comptime C: type, comptime name: []const u8, comptime note: []const u8) noreturn {
    const field = comptime if (std.zig.isValidId(name)) name else "@\"" ++ name ++ "\"";
    @compileError(api ++ ": `" ++ @typeName(T) ++ "` does not provide `" ++ name ++ "`, which this function needs.\n" ++
        "Add `." ++ field ++ " = ...` of type `" ++ @typeName(Function(C, name)) ++ "` to `" ++ @typeName(T) ++ "." ++ C.concept.decl_name ++ "`." ++
        (if (note.len > 0) "\n" ++ note else "") ++ "\n");
}

/// The helpers of the contract of `concept`, which every contract namespace
/// re-exports. Includes classification, validation and access to the functions,
/// with the same messages for all contracts.
///
/// ## Arguments
/// * `concept` (`comptime meta.contract.Concept`): The concept.
///
/// ## Returns
/// `type`: The type `meta.contract.Helpers(concept)`.
pub fn Helpers(comptime concept: meta.contract.Concept) type {
    return struct {
        /// The implementing type behind `T` (through a pointer, if the concept
        /// allows it).
        fn Implementor(comptime T: type) type {
            return if (concept.pointers) Base(T) else T;
        }

        /// Returns `true` if `T` (or, if the concept allows it, what it points
        /// to) declares the contract.
        ///
        /// ## Arguments
        /// * `T` (`comptime type`): The type to check.
        ///
        /// ## Returns
        /// `bool`: `true` if `T` (or, if the concept allows it, what it points
        /// to) declares the contract, `false` otherwise.
        pub fn implements(comptime T: type) bool {
            return comptime declares(Implementor(T), concept.decl_name);
        }

        /// The contract type `T` declares. Stops compilation, saying how to
        /// declare it, if `T` does not declare it, declares it with another
        /// type, or breaks a rule of its `validate`.
        ///
        /// ## Arguments
        /// * `T` (`comptime type`): The type.
        ///
        /// ## Returns
        /// `type`: The contract type `T` declares.
        pub fn Declared(comptime T: type) type {
            const I: type = Implementor(T);
            const declaration = concept.declaration[0] ++ @typeName(I) ++ concept.declaration[1];
            if (!implements(T))
                @compileError(concept.namespace ++ ": `" ++ @typeName(T) ++ "` is not " ++ concept.noun ++ " (it does not declare `" ++ concept.decl_name ++ "`).\n" ++
                    "Declare `pub const " ++ concept.decl_name ++ ": " ++ declaration ++ " = .{ ... };` (see `" ++ concept.namespace ++ "`)." ++
                    (if (concept.note.len > 0) "\n" ++ concept.note else "") ++ "\n");

            const C: type = @TypeOf(@field(I, concept.decl_name));
            if (@typeInfo(C) != .@"struct" or !@hasDecl(C, "concept") or !std.mem.eql(u8, C.concept.decl_name, concept.decl_name) or
                !@hasDecl(C, "Implementor") or C.Implementor != I)
                @compileError(concept.namespace ++ ": `" ++ @typeName(I) ++ "." ++ concept.decl_name ++ "` must have type `" ++ declaration ++ "`, got `" ++ @typeName(C) ++ "`." ++
                    (if (concept.note.len > 0) "\n" ++ concept.note else "") ++ "\n");

            if (@hasDecl(C, "validate"))
                C.validate(@field(I, concept.decl_name));

            return C;
        }

        /// The contract value `T` declares.
        ///
        /// ## Arguments
        /// * `T` (`comptime type`): The type.
        ///
        /// ## Returns
        /// `meta.contract.Helpers(concept).Declared(T)`: The contract value `T`
        /// declares.
        pub fn declared(comptime T: type) meta.contract.Helpers(concept).Declared(T) {
            return comptime @field(Implementor(T), concept.decl_name);
        }

        /// Returns `true` if the contract of `T` provides the function (or sets
        /// the field) `name`. Always `true` for required functions, when not
        /// `null` for optional ones, never for fields the contract does not
        /// have.
        ///
        /// ## Arguments
        /// * `T` (`comptime type`): The implementing type.
        /// * `name` (`comptime []const u8`): The field of the contract.
        ///
        /// ## Returns
        /// `bool`: `true` if the contract provides `name`, `false` otherwise.
        pub fn provides(comptime T: type, comptime name: []const u8) bool {
            return comptime @hasField(Declared(T), name) and switch (@typeInfo(@FieldType(Declared(T), name))) {
                .optional => @field(declared(T), name) != null,
                else => true,
            };
        }

        /// Returns the function `name` of the contract of `T`, or `null` if it
        /// is not provided. This is the optional counterpart of `function`, for
        /// operations that derive what is missing.
        ///
        /// ```zig
        /// if (comptime numeric.contract.lookup(C, "eq")) |f| return f(x, y);
        /// if (comptime numeric.contract.lookup(C, "ne")) |f| return !f(x, y);
        /// ```
        ///
        /// ## Arguments
        /// * `T` (`comptime type`): The implementing type.
        /// * `name` (`comptime []const u8`): The function.
        ///
        /// ## Returns
        /// `?meta.contract.Function(meta.contract.Helpers(concept).Declared(T), name)`:
        /// The function, or `null`.
        pub fn lookup(comptime T: type, comptime name: []const u8) ?meta.contract.Function(meta.contract.Helpers(concept).Declared(T), name) {
            comptime {
                if (!provides(T, name))
                    return null;

                return switch (@typeInfo(@FieldType(Declared(T), name))) {
                    .optional => @field(declared(T), name).?,
                    else => @field(declared(T), name),
                };
            }
        }

        /// Returns the function `name` of the contract of `T`. Stops
        /// compilation, naming the function and its type, if it is not
        /// provided.
        ///
        /// ## Arguments
        /// * `api` (`comptime []const u8`): The public function needing the
        ///   function.
        /// * `T` (`comptime type`): The implementing type.
        /// * `name` (`comptime []const u8`): The function.
        ///
        /// ## Returns
        /// `meta.contract.Function(meta.contract.Helpers(concept).Declared(T), name)`:
        /// The function.
        pub fn function(comptime api: []const u8, comptime T: type, comptime name: []const u8) meta.contract.Function(meta.contract.Helpers(concept).Declared(T), name) {
            comptime {
                if (!@hasField(Declared(T), name))
                    @compileError(api ++ ": not defined for `" ++ @typeName(T) ++ "`.\n");

                return lookup(T, name) orelse reportMissingFunction(api, Implementor(T), Declared(T), name, "");
            }
        }

        /// Stops compilation explaining that `api` needs the operation `name`,
        /// which `T` neither provides nor can derive.
        ///
        /// ## Arguments
        /// * `api` (`comptime []const u8`): The public function needing it.
        /// * `T` (`comptime type`): The implementing type.
        /// * `name` (`comptime []const u8`): The operation (a function of the
        ///   contract).
        /// * `alternatives` (`comptime []const u8`): What it can be derived
        ///   from (`"`cos` or `tan`"`), or `""`.
        ///
        /// ## Returns
        /// `noreturn`: Compilation stops.
        pub fn reportMissing(comptime api: []const u8, comptime T: type, comptime name: []const u8, comptime alternatives: []const u8) noreturn {
            reportMissingFunction(api, Implementor(T), Declared(T), name, if (alternatives.len > 0) "Alternatively provide " ++ alternatives ++ ", from which zsl derives it." else "");
        }

        /// Stops compilation, with the message of the public function `api`, if
        /// its argument `arg`, of type `T`, does not implement the contract.
        ///
        /// ## Arguments
        /// * `api` (`comptime []const u8`): The public function the check is
        ///   made for, for its messages (for example `"zsl.linalg.cg"`).
        /// * `arg` (`comptime []const u8`): The name of the argument, for the
        ///   messages.
        /// * `T` (`comptime type`): The type to check.
        ///
        /// ## Returns
        /// `void`
        pub fn require(comptime api: []const u8, comptime arg: []const u8, comptime T: type) void {
            comptime if (!implements(T))
                @compileError(api ++ ": " ++ arg ++ " must be " ++ concept.noun ++ " (implementing `" ++ concept.decl_name ++ "`" ++
                    (if (concept.pointers) ") or a pointer to one" else ")") ++ ", got\n\t" ++ arg ++ ": " ++ @typeName(T) ++ "\n");

            _ = Declared(T);
        }
    };
}
