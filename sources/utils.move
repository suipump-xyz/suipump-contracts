module suipump::utils {
    use std::string::{Self, String};

    public fun type_name_to_string<T>(): String {
        string::utf8(
            std::ascii::into_bytes(
                std::type_name::into_string(std::type_name::with_defining_ids<T>())
            )
        )
    }
}
