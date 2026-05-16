// suipump/sources/factory.move
// =============================
// Token creation factory.
// Uses a one-time-witness pattern to create new Coin<T> types.
// =============================

#[allow(duplicate_alias, lint(self_transfer))]
module suipump::factory {
    use sui::object::UID;
    use sui::coin::{Self, TreasuryCap, CoinMetadata, Coin};
    use sui::sui::SUI;
    use sui::clock::Clock;
    use std::string;

    use suipump::bonding_curve;
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::creator_vault;
    use suipump::creator_registry::{Self, CreatorRegistry};
    use suipump::curve_config::CurveConfig;
    use suipump::utils;
    use suipump::events;

    const EInsufficientCreationFee: u64 = 1;
    const EInvalidSymbolLength:      u64 = 2;
    const EInvalidNameLength:        u64 = 3;

    const CREATION_FEE_MIST: u64 = 500_000_000;
    const MAX_SYMBOL_LENGTH: u64 = 10;
    const MAX_NAME_LENGTH:    u64 = 32;

    public struct TokenRegistry has key {
        id:          UID,
        token_count: u64,
    }

    fun init(ctx: &mut TxContext) {
        let owner_cap = treasury::create(ctx.sender(), ctx);
        sui::transfer::public_transfer(owner_cap, ctx.sender());

        let registry = TokenRegistry {
            id:          object::new(ctx),
            token_count: 0,
        };
        sui::transfer::share_object(registry);

        creator_registry::share_registry(creator_registry::create_registry(ctx));
    }

    public fun register_token<T>(
        registry:           &mut TokenRegistry,
        creator_registry:   &mut CreatorRegistry,
        curve_config:       &CurveConfig,
        treasury_cap:       TreasuryCap<T>,
        metadata:           &CoinMetadata<T>,
        walrus_blob_id:     vector<u8>,
        _description_bytes: vector<u8>,
        creation_fee:       Coin<SUI>,
        platform_treasury:  &mut PlatformTreasury,
        clock:              &Clock,
        ctx:                &mut TxContext,
    ) {
        assert!(
            coin::value(&creation_fee) >= CREATION_FEE_MIST,
            EInsufficientCreationFee
        );

        let symbol = coin::get_symbol(metadata);
        let name   = coin::get_name(metadata);
        assert!(string::length(&name)   <= MAX_NAME_LENGTH,   EInvalidNameLength);
        assert!(std::ascii::length(&symbol) <= MAX_SYMBOL_LENGTH, EInvalidSymbolLength);

        let creator       = ctx.sender();
        let coin_type_str = utils::type_name_to_string<T>();
        let blob_id_str   = string::utf8(walrus_blob_id);

        treasury::deposit(platform_treasury, creation_fee);

        let curve_id = bonding_curve::create(treasury_cap, creator, curve_config, ctx);

        let vault_cap = creator_vault::create(creator, ctx);
        transfer::public_transfer(vault_cap, creator);

        registry.token_count = registry.token_count + 1;

        creator_registry::update_creator_metrics(creator_registry, creator, 0, false, false);

        events::emit_token_created(
            curve_id,
            coin_type_str,
            creator,
            name,
            string::from_ascii(symbol),
            blob_id_str,
            clock.timestamp_ms(),
        );
    }

    public fun register_token_for<T>(
        registry:           &mut TokenRegistry,
        creator_registry:   &mut CreatorRegistry,
        curve_config:       &CurveConfig,
        treasury_cap:       TreasuryCap<T>,
        metadata:           &CoinMetadata<T>,
        walrus_blob_id:     vector<u8>,
        _description_bytes: vector<u8>,
        creation_fee:       Coin<SUI>,
        platform_treasury:  &mut PlatformTreasury,
        clock:              &Clock,
        creator:            address,
        ctx:                &mut TxContext,
    ) {
        assert!(
            coin::value(&creation_fee) >= CREATION_FEE_MIST,
            EInsufficientCreationFee
        );

        let symbol = coin::get_symbol(metadata);
        let name   = coin::get_name(metadata);
        assert!(string::length(&name)   <= MAX_NAME_LENGTH,   EInvalidNameLength);
        assert!(std::ascii::length(&symbol) <= MAX_SYMBOL_LENGTH, EInvalidSymbolLength);

        let coin_type_str = utils::type_name_to_string<T>();
        let blob_id_str   = string::utf8(walrus_blob_id);

        treasury::deposit(platform_treasury, creation_fee);

        let curve_id = bonding_curve::create(treasury_cap, creator, curve_config, ctx);

        let vault_cap = creator_vault::create(creator, ctx);
        transfer::public_transfer(vault_cap, creator);

        registry.token_count = registry.token_count + 1;

        creator_registry::update_creator_metrics(creator_registry, creator, 0, false, false);

        events::emit_token_created(
            curve_id,
            coin_type_str,
            creator,
            name,
            string::from_ascii(symbol),
            blob_id_str,
            clock.timestamp_ms(),
        );
    }

    public fun token_count(registry: &TokenRegistry): u64 { registry.token_count }

    #[test_only]
    public fun init_for_testing(ctx: &mut TxContext) {
        init(ctx);
    }
}