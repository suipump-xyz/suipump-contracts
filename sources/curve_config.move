#[allow(duplicate_alias)]
module suipump::curve_config {
    use sui::object::{Self, UID};

    const VIRTUAL_SUI_USD_CENTS: u64 = 48000;
    const GRADUATION_USD_CENTS: u64 = 6_500_000;

    const ENotUpdater: u64 = 1;
    const EInvalidPrice: u64 = 2;

    public struct CurveConfig has key {
        id: UID,
        virtual_sui_usd_cents: u64,
        graduation_usd_cents: u64,
        sui_price_usd_cents: u64,
        updater: address,
        last_updated_epoch: u64,
    }

    fun init(ctx: &mut TxContext) {
        let config = CurveConfig {
            id: object::new(ctx),
            virtual_sui_usd_cents: VIRTUAL_SUI_USD_CENTS,
            graduation_usd_cents: GRADUATION_USD_CENTS,
            sui_price_usd_cents: 0,
            updater: ctx.sender(),
            last_updated_epoch: ctx.epoch(),
        };
        transfer::share_object(config);
    }

    public fun update_price(
        config: &mut CurveConfig,
        sui_price_usd_cents: u64,
        ctx: &TxContext,
    ) {
        assert!(ctx.sender() == config.updater, ENotUpdater);
        assert!(sui_price_usd_cents > 0, EInvalidPrice);
        config.sui_price_usd_cents = sui_price_usd_cents;
        config.last_updated_epoch = ctx.epoch();
    }

    public fun update_updater(
        config: &mut CurveConfig,
        new_updater: address,
        ctx: &TxContext,
    ) {
        assert!(ctx.sender() == config.updater, ENotUpdater);
        config.updater = new_updater;
    }

    public fun virtual_reserves_mist(config: &CurveConfig): u64 {
        if (config.sui_price_usd_cents == 0) { return 0 };
        ((config.virtual_sui_usd_cents as u128) * 1_000_000_000u128 / (config.sui_price_usd_cents as u128)) as u64
    }

    public fun graduation_threshold_mist(config: &CurveConfig): u64 {
        if (config.sui_price_usd_cents == 0) { return 0 };
        ((config.graduation_usd_cents as u128) * 1_000_000_000u128 / (config.sui_price_usd_cents as u128)) as u64
    }

    public fun sui_price_usd_cents(config: &CurveConfig): u64 {
        config.sui_price_usd_cents
    }

    public fun virtual_sui_usd_cents(config: &CurveConfig): u64 {
        config.virtual_sui_usd_cents
    }

    public fun graduation_usd_cents(config: &CurveConfig): u64 {
        config.graduation_usd_cents
    }

    public fun updater(config: &CurveConfig): address {
        config.updater
    }

    #[test_only]
    public fun init_for_testing(ctx: &mut TxContext) {
        init(ctx);
    }
}
