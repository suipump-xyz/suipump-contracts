#[test_only]
#[allow(unused_use, duplicate_alias)]
module suipump::events_tests {
    use sui::object::{Self, UID, ID};
    use std::string;
    use sui::clock::{Self, Clock};
    use suipump::events;

    fun dummy_id(ctx: &mut sui::tx_context::TxContext): ID {
        let uid = object::new(ctx);
        let id = object::uid_to_inner(&uid);
        object::delete(uid);
        id
    }

    #[test]
    fun test_emit_token_created_succeeds() {
        let ctx = &mut sui::tx_context::dummy();
        let curve_id = dummy_id(ctx);

        events::emit_token_created(
            curve_id,
            string::utf8(b"0xabc::coin::TEST"),
            @0xBEEF,
            string::utf8(b"Test Token"),
            string::utf8(b"TST"),
            string::utf8(b"blob123"),
            1000,
        );
    }

    #[test]
    fun test_emit_token_bought_succeeds() {
        let ctx = &mut sui::tx_context::dummy();
        let curve_id = dummy_id(ctx);

        events::emit_token_bought(
            curve_id,
            string::utf8(b"0xabc::coin::TEST"),
            @0xA001,
            1_000_000_000,
            500_000_000_000_000,
            800_000,
            200_000,
            2_000_000,
            1_000_000_000,
            500,
            2000,
        );
    }

    #[test]
    fun test_emit_token_sold_succeeds() {
        let ctx = &mut sui::tx_context::dummy();
        let curve_id = dummy_id(ctx);

        events::emit_token_sold(
            curve_id,
            string::utf8(b"0xabc::coin::TEST"),
            @0xA001,
            100_000_000_000_000,
            500_000_000,
            400_000,
            100_000,
            1_500_000,
            900_000_000,
            300,
            2500,
        );
    }

    #[test]
    fun test_emit_token_graduated_succeeds() {
        use std::option;

        let ctx = &mut sui::tx_context::dummy();
        let curve_id = dummy_id(ctx);
        let pool_id = dummy_id(ctx);

        events::emit_token_graduated(
            curve_id,
            string::utf8(b"0xabc::coin::TEST"),
            pool_id,
            option::none<ID>(),
            4_200_000_000_000,
            3000,
        );
    }

    #[test]
    fun test_emit_creator_fees_claimed_succeeds() {
        events::emit_creator_fees_claimed(@0xBEEF, 1_000_000_000, 4000);
    }

    #[test]
    fun test_emit_liquidity_locked_succeeds() {
        let ctx = &mut sui::tx_context::dummy();
        let curve_id = dummy_id(ctx);

        events::emit_liquidity_locked(
            curve_id,
            string::utf8(b"0xabc::coin::TEST"),
            4_200_000_000_000,
            200_000_000_000_000_000,
            5000,
        );
    }

    #[test]
    fun test_emit_split_config_updated_succeeds() {
        let clock = clock::create_for_testing(&mut sui::tx_context::dummy());
        events::emit_split_config_updated(@0xBEEF, 3, clock::timestamp_ms(&clock));
        clock::destroy_for_testing(clock);
    }

    #[test]
    fun test_emit_reputation_updated_succeeds() {
        let clock = clock::create_for_testing(&mut sui::tx_context::dummy());
        events::emit_reputation_updated(
            @0xBEEF,
            850,
            string::utf8(b"high_volume"),
            clock::timestamp_ms(&clock),
        );
        clock::destroy_for_testing(clock);
    }
}
