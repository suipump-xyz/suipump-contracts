#[test_only]
#[allow(unused_use, duplicate_alias, unused_let_mut)]
module suipump::launcher_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, TreasuryCap, Coin, CoinMetadata};
    use sui::sui::SUI;
    use sui::clock;
    use sui::coin_registry::{Self, Currency};
    use sui::transfer;

    use suipump::factory::{Self, TokenRegistry};
    use suipump::creator_registry::CreatorRegistry;
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::curve_config::{Self, CurveConfig};
    use suipump::launcher;

    const PLATFORM: address = @0xCAFE;
    const CREATOR:  address = @0xBEEF;
    const BACKEND:  address = @0xBAAD;

    public struct TESTTOKEN has key { id: sui::object::UID }

    fun setup_platform(scenario: &mut Scenario) {
        ts::next_tx(scenario, PLATFORM);
        factory::init_for_testing(ts::ctx(scenario));
        curve_config::init_for_testing(ts::ctx(scenario));
    }

    fun mint_test_sui(amount: u64, scenario: &mut Scenario): Coin<SUI> {
        coin::mint_for_testing<SUI>(amount, ts::ctx(scenario))
    }

    fun setup_coin_registry(scenario: &mut Scenario) {
        ts::next_tx(scenario, @0x0);
        let registry = coin_registry::create_coin_data_registry_for_testing(ts::ctx(scenario));
        coin_registry::share_for_testing(registry);
    }

    #[test]
    fun test_create_token_for_uses_explicit_creator() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        setup_coin_registry(&mut scenario);

        ts::next_tx(&mut scenario, BACKEND);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut coin_reg = ts::take_shared<coin_registry::CoinRegistry>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut coin_reg,
                6,
                b"TEST".to_string(),
                b"Test Token".to_string(),
                b"".to_string(),
                b"".to_string(),
                ts::ctx(&mut scenario),
            );

            let metadata_cap = initializer.finalize(ts::ctx(&mut scenario));
            transfer::public_transfer(treasury_cap, CREATOR);
            transfer::public_transfer(metadata_cap, CREATOR);

            ts::return_shared(treasury);
            ts::return_shared(coin_reg);
            ts::return_shared(registry);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut currency = ts::take_shared<Currency<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (metadata, borrow) = coin_registry::borrow_legacy_metadata(
                &mut currency, ts::ctx(&mut scenario),
            );

            let treasury_cap = ts::take_from_sender<TreasuryCap<TESTTOKEN>>(&scenario);
            let creation_fee = mint_test_sui(500_000_000, &mut scenario);
            let clock_obj = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            let curve_config = ts::take_shared<CurveConfig>(&scenario);
            factory::register_token_for<TESTTOKEN>(
                &mut registry,
                &mut creator_registry,
                &curve_config,
                treasury_cap,
                &metadata,
                b"blob123",
                b"desc",
                creation_fee,
                &mut treasury,
                &clock_obj,
                CREATOR,
                ts::ctx(&mut scenario),
            );
            ts::return_shared(curve_config);
            ts::return_shared(creator_registry);

            coin_registry::return_borrowed_legacy_metadata(
                &mut currency, metadata, borrow, ts::ctx(&mut scenario),
            );

            clock::destroy_for_testing(clock_obj);
            ts::return_shared(currency);
            ts::return_shared(treasury);
            ts::return_shared(registry);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_register_token_uses_sender_as_creator() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        setup_coin_registry(&mut scenario);

        ts::next_tx(&mut scenario, BACKEND);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut coin_reg = ts::take_shared<coin_registry::CoinRegistry>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut coin_reg,
                6,
                b"TEST".to_string(),
                b"Test Token".to_string(),
                b"".to_string(),
                b"".to_string(),
                ts::ctx(&mut scenario),
            );

            let metadata_cap = initializer.finalize(ts::ctx(&mut scenario));
            transfer::public_transfer(treasury_cap, CREATOR);
            transfer::public_transfer(metadata_cap, CREATOR);

            ts::return_shared(treasury);
            ts::return_shared(coin_reg);
            ts::return_shared(registry);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut currency = ts::take_shared<Currency<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (metadata, borrow) = coin_registry::borrow_legacy_metadata(
                &mut currency, ts::ctx(&mut scenario),
            );

            let treasury_cap = ts::take_from_sender<TreasuryCap<TESTTOKEN>>(&scenario);
            let creation_fee = mint_test_sui(500_000_000, &mut scenario);
            let clock_obj = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            let curve_config = ts::take_shared<CurveConfig>(&scenario);
            factory::register_token<TESTTOKEN>(
                &mut registry,
                &mut creator_registry,
                &curve_config,
                treasury_cap,
                &metadata,
                b"blob123",
                b"desc",
                creation_fee,
                &mut treasury,
                &clock_obj,
                ts::ctx(&mut scenario),
            );
            ts::return_shared(curve_config);
            ts::return_shared(creator_registry);

            coin_registry::return_borrowed_legacy_metadata(
                &mut currency, metadata, borrow, ts::ctx(&mut scenario),
            );

            clock::destroy_for_testing(clock_obj);
            ts::return_shared(currency);
            ts::return_shared(treasury);
            ts::return_shared(registry);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::factory::EInsufficientCreationFee)]
    fun test_create_token_for_rejects_insufficient_fee() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        setup_coin_registry(&mut scenario);

        ts::next_tx(&mut scenario, BACKEND);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut coin_reg = ts::take_shared<coin_registry::CoinRegistry>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut coin_reg,
                6,
                b"TEST".to_string(),
                b"Test Token".to_string(),
                b"".to_string(),
                b"".to_string(),
                ts::ctx(&mut scenario),
            );

            let metadata_cap = initializer.finalize(ts::ctx(&mut scenario));
            transfer::public_transfer(treasury_cap, CREATOR);
            transfer::public_transfer(metadata_cap, CREATOR);

            ts::return_shared(treasury);
            ts::return_shared(coin_reg);
            ts::return_shared(registry);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut currency = ts::take_shared<Currency<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (metadata, borrow) = coin_registry::borrow_legacy_metadata(
                &mut currency, ts::ctx(&mut scenario),
            );

            let treasury_cap = ts::take_from_sender<TreasuryCap<TESTTOKEN>>(&scenario);
            let small_fee = mint_test_sui(100, &mut scenario);
            let clock_obj = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            let curve_config = ts::take_shared<CurveConfig>(&scenario);
            factory::register_token_for<TESTTOKEN>(
                &mut registry,
                &mut creator_registry,
                &curve_config,
                treasury_cap,
                &metadata,
                b"blob",
                b"desc",
                small_fee,
                &mut treasury,
                &clock_obj,
                CREATOR,
                ts::ctx(&mut scenario),
            );
            ts::return_shared(curve_config);
            ts::return_shared(creator_registry);

            coin_registry::return_borrowed_legacy_metadata(
                &mut currency, metadata, borrow, ts::ctx(&mut scenario),
            );

            clock::destroy_for_testing(clock_obj);

            ts::return_shared(currency);
            ts::return_shared(treasury);
            ts::return_shared(registry);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::factory::EInvalidSymbolLength)]
    fun test_create_token_rejects_long_symbol() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        setup_coin_registry(&mut scenario);

        ts::next_tx(&mut scenario, BACKEND);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut coin_reg = ts::take_shared<coin_registry::CoinRegistry>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut coin_reg,
                6,
                b"VERYLONGSYMBOL".to_string(),
                b"Test Token".to_string(),
                b"".to_string(),
                b"".to_string(),
                ts::ctx(&mut scenario),
            );

            let metadata_cap = initializer.finalize(ts::ctx(&mut scenario));
            transfer::public_transfer(treasury_cap, CREATOR);
            transfer::public_transfer(metadata_cap, CREATOR);

            ts::return_shared(treasury);
            ts::return_shared(coin_reg);
            ts::return_shared(registry);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut currency = ts::take_shared<Currency<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (metadata, borrow) = coin_registry::borrow_legacy_metadata(
                &mut currency, ts::ctx(&mut scenario),
            );

            let treasury_cap = ts::take_from_sender<TreasuryCap<TESTTOKEN>>(&scenario);
            let creation_fee = mint_test_sui(500_000_000, &mut scenario);
            let clock_obj = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            let curve_config = ts::take_shared<CurveConfig>(&scenario);
            factory::register_token_for<TESTTOKEN>(
                &mut registry,
                &mut creator_registry,
                &curve_config,
                treasury_cap,
                &metadata,
                b"blob",
                b"desc",
                creation_fee,
                &mut treasury,
                &clock_obj,
                CREATOR,
                ts::ctx(&mut scenario),
            );
            ts::return_shared(curve_config);
            ts::return_shared(creator_registry);

            coin_registry::return_borrowed_legacy_metadata(
                &mut currency, metadata, borrow, ts::ctx(&mut scenario),
            );

            clock::destroy_for_testing(clock_obj);
            ts::return_shared(currency);
            ts::return_shared(treasury);
            ts::return_shared(registry);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::factory::EInvalidNameLength)]
    fun test_create_token_rejects_long_name() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        setup_coin_registry(&mut scenario);

        ts::next_tx(&mut scenario, BACKEND);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut coin_reg = ts::take_shared<coin_registry::CoinRegistry>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut coin_reg,
                6,
                b"TST".to_string(),
                b"This name is way too long and exceeds the maximum limit of thirty two characters".to_string(),
                b"".to_string(),
                b"".to_string(),
                ts::ctx(&mut scenario),
            );

            let metadata_cap = initializer.finalize(ts::ctx(&mut scenario));
            transfer::public_transfer(treasury_cap, CREATOR);
            transfer::public_transfer(metadata_cap, CREATOR);

            ts::return_shared(treasury);
            ts::return_shared(coin_reg);
            ts::return_shared(registry);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut registry = ts::take_shared<TokenRegistry>(&scenario);
            let mut currency = ts::take_shared<Currency<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);

            let (metadata, borrow) = coin_registry::borrow_legacy_metadata(
                &mut currency, ts::ctx(&mut scenario),
            );

            let treasury_cap = ts::take_from_sender<TreasuryCap<TESTTOKEN>>(&scenario);
            let creation_fee = mint_test_sui(500_000_000, &mut scenario);
            let clock_obj = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            let curve_config = ts::take_shared<CurveConfig>(&scenario);
            factory::register_token_for<TESTTOKEN>(
                &mut registry,
                &mut creator_registry,
                &curve_config,
                treasury_cap,
                &metadata,
                b"blob",
                b"desc",
                creation_fee,
                &mut treasury,
                &clock_obj,
                CREATOR,
                ts::ctx(&mut scenario),
            );
            ts::return_shared(curve_config);
            ts::return_shared(creator_registry);

            coin_registry::return_borrowed_legacy_metadata(
                &mut currency, metadata, borrow, ts::ctx(&mut scenario),
            );

            clock::destroy_for_testing(clock_obj);
            ts::return_shared(currency);
            ts::return_shared(treasury);
            ts::return_shared(registry);
        };
        ts::end(scenario);
    }
}
