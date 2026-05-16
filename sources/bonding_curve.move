// suipump/sources/bonding_curve.move
// ====================================
// Core bonding curve AMM object.
// One BondingCurve<T> shared object exists per token type T.
// Holds the TreasuryCap<T> — all minting and burning flow through here.
// Pricing: constant product formula with virtual reserves.
// ====================================

#[allow(unused_use, duplicate_alias, unused_const)]
module suipump::bonding_curve {
    use sui::object::{UID, ID};
    use sui::coin::{Self, TreasuryCap, Coin};
    use sui::sui::SUI;
    use sui::balance::{Self, Balance};
    use suipump::curve_config;

    const VIRTUAL_SUI_RESERVES_MIST:   u64 = 30_000_000_000;
    const VIRTUAL_TOKEN_RESERVES:      u64 = 1_073_000_191_000_000_000;
    const TOTAL_SUPPLY:                u64 = 1_000_000_000_000_000_000;
    const LP_RESERVE_TOKENS:           u64 = 200_000_000_000_000_000;
    const GRADUATION_THRESHOLD_MIST:   u64 = 4_200_000_000_000;
    const PLATFORM_FEE_BPS:            u64 = 80;
    const CREATOR_FEE_BPS:             u64 = 20;
    const BPS_DENOMINATOR:             u64 = 10_000;

    const EZeroAmount:          u64 = 1;
    const EAlreadyGraduated:    u64 = 2;
    const ENotGraduated:        u64 = 3;
    const EInsufficientOutput:  u64 = 4;
    const EDivisionByZero:      u64 = 6;
    const EInvalidReserves:     u64 = 7;

    public struct BondingCurve<phantom T> has key {
        id: UID,
        virtual_sui_reserves:   u64,
        virtual_token_reserves: u64,
        real_sui_reserves:      u64,
        real_token_reserves:    u64,
        sui_balance:            Balance<SUI>,
        graduation_threshold:   u64,
        graduated:              bool,
        total_supply:           u64,
        lp_reserve_tokens:      u64,
        platform_fee_bps:       u64,
        creator_fee_bps:        u64,
        creator:                address,
        treasury_cap:           TreasuryCap<T>,
        total_volume_sui_mist:  u64,
        total_trades:           u64,
        buy_count:              u64,
        sell_count:             u64,
    }

    public(package) fun create<T>(
        treasury_cap: TreasuryCap<T>,
        creator: address,
        curve_config: &curve_config::CurveConfig,
        ctx: &mut TxContext,
    ): ID {
        let tokens_on_curve = TOTAL_SUPPLY - LP_RESERVE_TOKENS;

        let virtual_sui = if (curve_config::sui_price_usd_cents(curve_config) > 0) {
            curve_config::virtual_reserves_mist(curve_config)
        } else {
            VIRTUAL_SUI_RESERVES_MIST
        };

        let threshold = if (curve_config::sui_price_usd_cents(curve_config) > 0) {
            curve_config::graduation_threshold_mist(curve_config)
        } else {
            GRADUATION_THRESHOLD_MIST
        };

        let curve = BondingCurve<T> {
            id: object::new(ctx),
            virtual_sui_reserves:   virtual_sui,
            virtual_token_reserves: VIRTUAL_TOKEN_RESERVES,
            real_sui_reserves:      0,
            real_token_reserves:    tokens_on_curve,
            sui_balance:            balance::zero<SUI>(),
            graduation_threshold:   threshold,
            graduated:              false,
            total_supply:           TOTAL_SUPPLY,
            lp_reserve_tokens:      LP_RESERVE_TOKENS,
            platform_fee_bps:       PLATFORM_FEE_BPS,
            creator_fee_bps:        CREATOR_FEE_BPS,
            creator,
            treasury_cap,
            total_volume_sui_mist:  0,
            total_trades:           0,
            buy_count:              0,
            sell_count:             0,
        };

        let curve_id = object::id(&curve);
        sui::transfer::share_object(curve);
        curve_id
    }

    public fun calculate_tokens_out<T>(curve: &BondingCurve<T>, sui_in: u64): u64 {
        assert!(sui_in > 0, EZeroAmount);

        let eff_sui = (curve.virtual_sui_reserves as u128) + (curve.real_sui_reserves as u128);
        let eff_tok = (curve.virtual_token_reserves as u128) + (curve.real_token_reserves as u128);

        assert!(eff_sui > 0, EInvalidReserves);

        let numerator   = eff_tok * (sui_in as u128);
        let denominator = eff_sui + (sui_in as u128);

        assert!(denominator > 0, EDivisionByZero);

        let tokens_out = numerator / denominator;

        let max_tokens = (curve.real_token_reserves as u128);
        if (tokens_out > max_tokens) { return max_tokens as u64 };
        tokens_out as u64
    }

    public fun calculate_sui_out<T>(curve: &BondingCurve<T>, tokens_in: u64): u64 {
        assert!(tokens_in > 0, EZeroAmount);

        let eff_sui = (curve.virtual_sui_reserves as u128) + (curve.real_sui_reserves as u128);
        let eff_tok = (curve.virtual_token_reserves as u128) + (curve.real_token_reserves as u128);

        assert!(eff_tok > 0, EInvalidReserves);

        let numerator   = eff_sui * (tokens_in as u128);
        let denominator = eff_tok + (tokens_in as u128);

        assert!(denominator > 0, EDivisionByZero);

        let sui_out = numerator / denominator;

        let max_sui = (curve.real_sui_reserves as u128);
        if (sui_out > max_sui) { return max_sui as u64 };
        sui_out as u64
    }

    public fun spot_price_mist<T>(curve: &BondingCurve<T>): u64 {
        let eff_sui = (curve.virtual_sui_reserves as u128) + (curve.real_sui_reserves as u128);
        let eff_tok = (curve.virtual_token_reserves as u128) + (curve.real_token_reserves as u128);
        if (eff_tok == 0) { return 0 };
        ((eff_sui * 1_000_000_000u128) / eff_tok) as u64
    }

    public fun curve_progress_bps<T>(curve: &BondingCurve<T>): u64 {
        if (curve.graduation_threshold == 0) { return 10_000 };
        let progress = ((curve.real_sui_reserves as u128) * 10_000u128)
            / (curve.graduation_threshold as u128);
        if (progress > 10_000) { return 10_000 };
        progress as u64
    }

    public fun calculate_fees(gross_sui: u64, platform_bps: u64, creator_bps: u64): (u64, u64) {
        let platform_fee = (gross_sui as u128) * (platform_bps as u128) / (BPS_DENOMINATOR as u128);
        let creator_fee  = (gross_sui as u128) * (creator_bps  as u128) / (BPS_DENOMINATOR as u128);
        (platform_fee as u64, creator_fee as u64)
    }

    public(package) fun execute_buy<T>(
        curve:    &mut BondingCurve<T>,
        payment:  Coin<SUI>,
        min_out:  u64,
        ctx:      &mut TxContext,
    ): (Coin<T>, Coin<SUI>, Coin<SUI>, u64) {
        assert!(!curve.graduated, EAlreadyGraduated);

        let gross_sui = coin::value(&payment);
        assert!(gross_sui > 0, EZeroAmount);

        let (platform_fee, creator_fee) = calculate_fees(
            gross_sui, curve.platform_fee_bps, curve.creator_fee_bps
        );
        let total_fee = platform_fee + creator_fee;
        let net_sui   = gross_sui - total_fee;

        let tokens_out = calculate_tokens_out(curve, net_sui);
        assert!(tokens_out >= min_out, EInsufficientOutput);
        assert!(tokens_out <= curve.real_token_reserves, EInvalidReserves);

        curve.real_sui_reserves   = curve.real_sui_reserves + net_sui;
        curve.real_token_reserves = curve.real_token_reserves - tokens_out;

        curve.total_volume_sui_mist = curve.total_volume_sui_mist + gross_sui;
        curve.total_trades          = curve.total_trades + 1;
        curve.buy_count             = curve.buy_count + 1;

        let mut payment_mut = payment;
        let platform_fee_coin = coin::split(&mut payment_mut, platform_fee, ctx);
        let creator_fee_coin  = coin::split(&mut payment_mut, creator_fee, ctx);

        balance::join(&mut curve.sui_balance, coin::into_balance(payment_mut));

        let tokens = coin::mint(&mut curve.treasury_cap, tokens_out, ctx);

        (tokens, platform_fee_coin, creator_fee_coin, gross_sui)
    }

    public(package) fun execute_sell<T>(
        curve:       &mut BondingCurve<T>,
        tokens:      Coin<T>,
        min_sui_out: u64,
        ctx:         &mut TxContext,
    ): (Coin<SUI>, Coin<SUI>, Coin<SUI>, u64) {
        assert!(!curve.graduated, EAlreadyGraduated);

        let tokens_in = coin::value(&tokens);
        assert!(tokens_in > 0, EZeroAmount);

        let gross_sui_out = calculate_sui_out(curve, tokens_in);

        let (platform_fee, creator_fee) = calculate_fees(
            gross_sui_out, curve.platform_fee_bps, curve.creator_fee_bps
        );
        let total_fee   = platform_fee + creator_fee;
        let net_sui_out = gross_sui_out - total_fee;
        assert!(net_sui_out >= min_sui_out, EInsufficientOutput);

        curve.real_sui_reserves   = curve.real_sui_reserves - gross_sui_out;
        curve.real_token_reserves = curve.real_token_reserves + tokens_in;

        curve.total_volume_sui_mist = curve.total_volume_sui_mist + gross_sui_out;
        curve.total_trades          = curve.total_trades + 1;
        curve.sell_count            = curve.sell_count + 1;

        coin::burn(&mut curve.treasury_cap, tokens);

        let mut sui_out_balance = balance::split(&mut curve.sui_balance, gross_sui_out);
        let platform_fee_coin   = coin::from_balance(balance::split(&mut sui_out_balance, platform_fee), ctx);
        let creator_fee_coin    = coin::from_balance(balance::split(&mut sui_out_balance, creator_fee), ctx);
        let sui_to_seller       = coin::from_balance(sui_out_balance, ctx);

        (sui_to_seller, platform_fee_coin, creator_fee_coin, gross_sui_out)
    }

    public(package) fun execute_graduation<T>(
        curve: &mut BondingCurve<T>,
        ctx: &mut TxContext,
    ): (Coin<SUI>, Coin<T>) {
        assert!(!curve.graduated, EAlreadyGraduated);
        assert!(
            curve.real_sui_reserves >= curve.graduation_threshold,
            ENotGraduated
        );

        curve.graduated = true;

        // Extract ALL SUI from sui_balance for Cetus pool creation
        let total_sui = balance::value(&curve.sui_balance);
        let sui_for_pool = if (total_sui > 0) {
            coin::from_balance(
                balance::split(&mut curve.sui_balance, total_sui), ctx
            )
        } else {
            coin::zero<SUI>(ctx)
        };

        // Mint ALL remaining tokens (LP reserve + curve tokens) for Cetus pool
        let total_tokens = curve.lp_reserve_tokens + curve.real_token_reserves;
        curve.lp_reserve_tokens = 0;
        curve.real_token_reserves = 0;

        let tokens_for_pool = if (total_tokens > 0) {
            coin::mint(&mut curve.treasury_cap, total_tokens, ctx)
        } else {
            coin::zero<T>(ctx)
        };

        (sui_for_pool, tokens_for_pool)
    }

    public fun curve_id<T>(curve: &BondingCurve<T>): ID            { object::id(curve) }
    public fun creator<T>(curve: &BondingCurve<T>): address         { curve.creator }
    public fun graduated<T>(curve: &BondingCurve<T>): bool          { curve.graduated }
    public fun real_sui_reserves<T>(curve: &BondingCurve<T>): u64   { curve.real_sui_reserves }
    public fun real_token_reserves<T>(curve: &BondingCurve<T>): u64 { curve.real_token_reserves }
    public fun total_trades<T>(curve: &BondingCurve<T>): u64        { curve.total_trades }
    public fun buy_count<T>(curve: &BondingCurve<T>): u64          { curve.buy_count }
    public fun sell_count<T>(curve: &BondingCurve<T>): u64           { curve.sell_count }
    public fun graduation_threshold<T>(curve: &BondingCurve<T>): u64 { curve.graduation_threshold }
    public fun platform_fee_bps<T>(curve: &BondingCurve<T>): u64   { curve.platform_fee_bps }
    public fun creator_fee_bps<T>(curve: &BondingCurve<T>): u64    { curve.creator_fee_bps }
    public fun is_ready_to_graduate<T>(curve: &BondingCurve<T>): bool {
        !curve.graduated && curve.real_sui_reserves >= curve.graduation_threshold
    }

    #[test_only]
    public fun create_for_testing<T>(
        treasury_cap: TreasuryCap<T>,
        creator: address,
        curve_config: &curve_config::CurveConfig,
        ctx: &mut TxContext,
    ) {
        create(treasury_cap, creator, curve_config, ctx);
    }

    #[test_only]
    public fun real_sui_reserves_for_test<T>(curve: &BondingCurve<T>): u64 {
        curve.real_sui_reserves
    }

    #[test_only]
    public fun real_token_reserves_for_test<T>(curve: &BondingCurve<T>): u64 {
        curve.real_token_reserves
    }

    #[test_only]
    public fun set_real_sui_reserves_for_test<T>(curve: &mut BondingCurve<T>, amount: u64) {
        curve.real_sui_reserves = amount;
    }

    #[test_only]
    public fun set_graduated_for_test<T>(curve: &mut BondingCurve<T>, value: bool) {
        curve.graduated = value;
    }
}