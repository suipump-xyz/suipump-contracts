// suipump/sources/launcher.move
// Token creation launcher -- calls factory::register_token with fully qualified names.
// Avoids the compiler bug where 'use' aliases shadow built-in types.

module suipump::launcher {
    entry fun create_token<T: drop>(
        registry:           &mut suipump::factory::TokenRegistry,
        creator_registry:   &mut suipump::creator_registry::CreatorRegistry,
        curve_config:       &suipump::curve_config::CurveConfig,
        treasury_cap:        sui::coin::TreasuryCap<T>,
        metadata:            &sui::coin::CoinMetadata<T>,
        walrus_blob_id:      vector<u8>,
        description:         vector<u8>,
        creation_fee:        sui::coin::Coin<sui::sui::SUI>,
        platform_treasury:   &mut suipump::treasury::PlatformTreasury,
        clock:               &sui::clock::Clock,
        ctx:                 &mut sui::tx_context::TxContext,
    ) {
        suipump::factory::register_token<T>(
            registry,
            creator_registry,
            curve_config,
            treasury_cap,
            metadata,
            walrus_blob_id,
            description,
            creation_fee,
            platform_treasury,
            clock,
            ctx,
        );
    }

    entry fun create_token_for<T: drop>(
        registry:           &mut suipump::factory::TokenRegistry,
        creator_registry:   &mut suipump::creator_registry::CreatorRegistry,
        curve_config:       &suipump::curve_config::CurveConfig,
        treasury_cap:        sui::coin::TreasuryCap<T>,
        metadata:            &sui::coin::CoinMetadata<T>,
        walrus_blob_id:      vector<u8>,
        description:         vector<u8>,
        creation_fee:        sui::coin::Coin<sui::sui::SUI>,
        platform_treasury:   &mut suipump::treasury::PlatformTreasury,
        clock:               &sui::clock::Clock,
        creator:             address,
        ctx:                 &mut sui::tx_context::TxContext,
    ) {
        suipump::factory::register_token_for<T>(
            registry,
            creator_registry,
            curve_config,
            treasury_cap,
            metadata,
            walrus_blob_id,
            description,
            creation_fee,
            platform_treasury,
            clock,
            creator,
            ctx,
        );
    }
}
