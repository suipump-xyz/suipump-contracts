// suipump/sources/trading.move
// =============================
// Public entry points for buying and selling on the bonding curve.
// Delegates pricing + reserve mutation to bonding_curve.move.
// Delegates fee routing to treasury.move and creator_vault.move.
// Emits events via events.move.
// =============================

#[allow(lint(self_transfer))]
module suipump::trading {
    use sui::coin::Coin;
    use sui::sui::SUI;
    use sui::clock::Clock;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::creator_vault::{Self, CreatorVault};
    use suipump::creator_registry::{Self, CreatorRegistry};
    use suipump::reputation;
    use suipump::utils;
    use suipump::events;



    public fun buy<T>(
        curve:             &mut BondingCurve<T>,
        payment:           Coin<SUI>,
        min_tokens_out:    u64,
        platform_treasury: &mut PlatformTreasury,
        creator_vault:     &mut CreatorVault,
        creator_registry:  &mut CreatorRegistry,
        clock:             &Clock,
        ctx:               &mut TxContext,
    ) {
        let curve_id      = bonding_curve::curve_id(curve);
        let coin_type_str = utils::type_name_to_string<T>();
        let buyer         = ctx.sender();

        let (tokens, platform_fee_coin, creator_fee_coin, gross_sui) =
            bonding_curve::execute_buy(curve, payment, min_tokens_out, ctx);

        let tokens_received   = sui::coin::value(&tokens);
        let platform_fee_mist = sui::coin::value(&platform_fee_coin);
        let creator_fee_mist  = sui::coin::value(&creator_fee_coin);
        let new_price         = bonding_curve::spot_price_mist(curve);
        let new_reserves      = bonding_curve::real_sui_reserves(curve);
        let progress_bps      = bonding_curve::curve_progress_bps(curve);

        treasury::deposit(platform_treasury, platform_fee_coin);
        creator_vault::deposit(creator_vault, creator_fee_coin);

        sui::transfer::public_transfer(tokens, buyer);

        events::emit_token_bought(
            curve_id,
            coin_type_str,
            buyer,
            gross_sui,
            tokens_received,
            platform_fee_mist,
            creator_fee_mist,
            new_price,
            new_reserves,
            progress_bps,
            clock.timestamp_ms(),
        );

        let creator = bonding_curve::creator(curve);
        let graduated = bonding_curve::graduated(curve);
        creator_registry::update_creator_metrics(creator_registry, creator, gross_sui, graduated, false);
        let metrics = creator_registry::creator_metrics(creator_registry, creator);
        let score = reputation::calculate_score(&metrics);
        events::emit_reputation_updated(creator, score, b"buy".to_string(), clock.timestamp_ms());
    }

    public fun sell<T>(
        curve:              &mut BondingCurve<T>,
        tokens:             Coin<T>,
        min_sui_out:        u64,
        platform_treasury:  &mut PlatformTreasury,
        creator_vault:      &mut CreatorVault,
        creator_registry:   &mut CreatorRegistry,
        clock:              &Clock,
        ctx:                &mut TxContext,
    ) {
        let curve_id      = bonding_curve::curve_id(curve);
        let coin_type_str = utils::type_name_to_string<T>();
        let seller        = ctx.sender();
        let tokens_sold   = sui::coin::value(&tokens);

        let (sui_to_seller, platform_fee_coin, creator_fee_coin, gross_sui_out) =
            bonding_curve::execute_sell(curve, tokens, min_sui_out, ctx);

        let sui_received = sui::coin::value(&sui_to_seller);
        let platform_fee_mist = sui::coin::value(&platform_fee_coin);
        let creator_fee_mist  = sui::coin::value(&creator_fee_coin);
        let new_price         = bonding_curve::spot_price_mist(curve);
        let new_reserves      = bonding_curve::real_sui_reserves(curve);
        let progress_bps      = bonding_curve::curve_progress_bps(curve);

        treasury::deposit(platform_treasury, platform_fee_coin);
        creator_vault::deposit(creator_vault, creator_fee_coin);

        sui::transfer::public_transfer(sui_to_seller, seller);

        events::emit_token_sold(
            curve_id,
            coin_type_str,
            seller,
            tokens_sold,
            sui_received,
            platform_fee_mist,
            creator_fee_mist,
            new_price,
            new_reserves,
            progress_bps,
            clock.timestamp_ms(),
        );

        let creator = bonding_curve::creator(curve);
        let graduated = bonding_curve::graduated(curve);
        let is_early_sell = reputation::check_early_sell(curve, seller);
        creator_registry::update_creator_metrics(creator_registry, creator, gross_sui_out, graduated, is_early_sell);
        let metrics = creator_registry::creator_metrics(creator_registry, creator);
        let score = reputation::calculate_score(&metrics);
        events::emit_reputation_updated(creator, score, b"sell".to_string(), clock.timestamp_ms());
    }
}