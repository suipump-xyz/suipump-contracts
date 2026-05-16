#[allow(lint(self_transfer), unused_use)]
module suipump::graduation {
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::clock::Clock;
    use std::string::String;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::utils;
    use suipump::events;

    public fun trigger<T>(
        curve: &mut BondingCurve<T>,
        clock: &Clock,
        ctx:   &mut TxContext,
    ) {
        let curve_id = bonding_curve::curve_id(curve);
        let coin_type_str = utils::type_name_to_string<T>();
        let final_reserves = bonding_curve::real_sui_reserves(curve);

        // Step 1: Extract ALL reserves (coins transferred to caller for backend Cetus pool creation)
        let (sui_for_pool, tokens_for_pool) = bonding_curve::execute_graduation(curve, ctx);

        // Step 2: Emit TokenGraduated with placeholder pool ID (curve ID)
        // Backend fills real Cetus pool ID after pool creation via SDK
        events::emit_token_graduated(
            curve_id,
            coin_type_str,
            curve_id,
            std::option::none<ID>(),
            final_reserves,
            clock.timestamp_ms(),
        );

        // Step 3: Emit LiquidityLocked event
        events::emit_liquidity_locked(
            curve_id,
            coin_type_str,
            coin::value(&sui_for_pool),
            coin::value(&tokens_for_pool),
            clock.timestamp_ms(),
        );

        // Step 4: Transfer coins to sender (backend/relayer for Cetus pool creation)
        sui::transfer::public_transfer(sui_for_pool, ctx.sender());
        sui::transfer::public_transfer(tokens_for_pool, ctx.sender());
    }

}
