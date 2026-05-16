#[test_only]
#[allow(unused_use, duplicate_alias, unused_const, unused_let_mut)]
module suipump::graduation_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::clock;
    use sui::coin_registry::{Self};
    use sui::transfer;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::creator_vault::{Self, CreatorVault};
    use suipump::graduation::{Self};
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::trading;
    use suipump::factory::Self;
    use suipump::creator_registry::{Self, CreatorRegistry};
    use suipump::curve_config::{Self, CurveConfig};

    const PLATFORM: address = @0xCAFE;
    const CREATOR:  address = @0xBEEF;
    const TRIGGER:  address = @0xA001;

    const TOTAL_SUPPLY: u64 = 1_000_000_000_000_000_000;

    public struct TESTTOKEN has key, store { id: sui::object::UID }

    fun setup_platform(scenario: &mut Scenario) {
        ts::next_tx(scenario, PLATFORM);
        factory::init_for_testing(ts::ctx(scenario));
        curve_config::init_for_testing(ts::ctx(scenario));
    }

    fun mint_test_sui(amount: u64, scenario: &mut Scenario): Coin<SUI> {
        coin::mint_for_testing<SUI>(amount, ts::ctx(scenario))
    }

    fun create_test_curve(scenario: &mut Scenario) {
        ts::next_tx(scenario, @0x0);
        {
            let registry = coin_registry::create_coin_data_registry_for_testing(ts::ctx(scenario));
            coin_registry::share_for_testing(registry);
        };

        ts::next_tx(scenario, CREATOR);
        {
            let mut registry = ts::take_shared<coin_registry::CoinRegistry>(scenario);
            let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
                &mut registry,
                9,
                b"TEST".to_string(),
                b"Test Token".to_string(),
                b"A test token".to_string(),
                b"".to_string(),
                ts::ctx(scenario),
            );
            let metadata_cap = initializer.finalize(ts::ctx(scenario));
            transfer::public_transfer(metadata_cap, CREATOR);
            ts::return_shared(registry);

            let curve_config = ts::take_shared<CurveConfig>(scenario);
            bonding_curve::create_for_testing(treasury_cap, CREATOR, &curve_config, ts::ctx(scenario));
            ts::return_shared(curve_config);
            creator_vault::create_vault_for_testing_without_cap(CREATOR, ts::ctx(scenario));
        };
    }

    fun trigger_graduation(scenario: &mut Scenario) {
        ts::next_tx(scenario, TRIGGER);
        {
            let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(scenario);
            bonding_curve::set_real_sui_reserves_for_test(&mut curve, 4_200_000_000_000);
            let clock = clock::create_for_testing(ts::ctx(scenario));
            graduation::trigger<TESTTOKEN>(&mut curve, &clock, ts::ctx(scenario));
            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
        };
    }

    #[test]
    fun test_graduation_not_ready_below_threshold() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(1_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            assert!(!bonding_curve::is_ready_to_graduate(&curve), 0);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_graduation_ready_at_threshold() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            bonding_curve::set_real_sui_reserves_for_test(&mut curve, 4_200_000_000_000);
            assert!(bonding_curve::is_ready_to_graduate(&curve), 0);
            ts::return_shared(curve);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_graduation_sets_graduated_flag() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        trigger_graduation(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        assert!(bonding_curve::graduated(&curve), 0);
        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_graduation_returns_all_tokens() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        trigger_graduation(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let tokens = ts::take_from_sender<Coin<TESTTOKEN>>(&scenario);
            let sui_coin = ts::take_from_sender<Coin<SUI>>(&scenario);
            assert!(coin::value(&tokens) == TOTAL_SUPPLY, 0);
            assert!(coin::value(&sui_coin) == 0, 1);
            coin::burn_for_testing(tokens);
            coin::burn_for_testing(sui_coin);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_graduation_returns_sui_after_buys() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(10_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };

        trigger_graduation(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let tokens = ts::take_from_sender<Coin<TESTTOKEN>>(&scenario);
            let sui_coin = ts::take_from_sender<Coin<SUI>>(&scenario);
            assert!(coin::value(&tokens) > 0, 0);
            assert!(coin::value(&sui_coin) > 0, 1);
            coin::burn_for_testing(tokens);
            coin::burn_for_testing(sui_coin);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EAlreadyGraduated)]
    fun test_buy_after_graduation_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        trigger_graduation(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(1_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::ENotGraduated)]
    fun test_trigger_without_threshold_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(1_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };

        ts::next_tx(&mut scenario, TRIGGER);
        {
            let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let clock = clock::create_for_testing(ts::ctx(&mut scenario));
            graduation::trigger<TESTTOKEN>(&mut curve, &clock, ts::ctx(&mut scenario));
            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_graduation_once_prevents_retrigger() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        trigger_graduation(&mut scenario);

        ts::next_tx(&mut scenario, TRIGGER);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        assert!(bonding_curve::graduated(&curve), 0);
        ts::return_shared(curve);
        ts::end(scenario);
    }
}
