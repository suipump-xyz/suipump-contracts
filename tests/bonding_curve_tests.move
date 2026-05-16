// suipump/tests/bonding_curve_tests.move
// =========================================
// Comprehensive tests for bonding curve pricing and trading logic.
// Run with: sui move test --filter bonding_curve
// =========================================

#[test_only]
#[allow(unused_use, duplicate_alias, unused_const, unused_let_mut)]
module suipump::bonding_curve_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, TreasuryCap, Coin};
    use sui::sui::SUI;
    use sui::clock;
    use sui::coin_registry::{Self};
    use sui::transfer;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::creator_vault::{Self, CreatorVault, CreatorOwnerCap};
    use suipump::trading;
    use suipump::factory::Self;
    use suipump::creator_registry::{Self, CreatorRegistry};
    use suipump::curve_config::{Self, CurveConfig};

    const PLATFORM: address = @0xCAFE;
    const CREATOR:  address = @0xBEEF;
    const BUYER1:   address = @0xA001;
    const BUYER2:   address = @0xA002;
    const SELLER1:  address = @0xA003;

    public struct TESTTOKEN has key { id: sui::object::UID }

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

    #[test]
    fun test_initial_price_is_nonzero() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        let price = bonding_curve::spot_price_mist(&curve);
        assert!(price > 0, 0);
        assert!(price < 100, 1);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_buy_increases_price() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));

            let price_before = bonding_curve::spot_price_mist(&curve);
            let payment      = mint_test_sui(1_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            let price_after = bonding_curve::spot_price_mist(&curve);
            assert!(price_after > price_before, 0);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_sell_decreases_price() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(5_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            let price_after_buy = bonding_curve::spot_price_mist(&curve);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);

            ts::next_tx(&mut scenario, BUYER1);
            let mut tokens = ts::take_from_sender<Coin<TESTTOKEN>>(&scenario);
            let token_balance = coin::value(&tokens);

            let mut curve2   = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury2= ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault2   = ts::take_shared<CreatorVault>(&scenario);
            let clock2       = clock::create_for_testing(ts::ctx(&mut scenario));

            let half = coin::split(&mut tokens, token_balance / 2, ts::ctx(&mut scenario));
            sui::transfer::public_transfer(tokens, BUYER1);

            let mut creator_registry2 = ts::take_shared<CreatorRegistry>(&scenario);
            trading::sell(&mut curve2, half, 0, &mut treasury2, &mut vault2, &mut creator_registry2, &clock2, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry2);

            let price_after_sell = bonding_curve::spot_price_mist(&curve2);
            assert!(price_after_sell < price_after_buy, 0);

            clock::destroy_for_testing(clock2);
            ts::return_shared(curve2);
            ts::return_shared(treasury2);
            ts::return_shared(vault2);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_buy_reserves_update_correctly() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));

            let reserves_before = bonding_curve::real_sui_reserves_for_test(&curve);
            std::unit_test::assert_eq!(reserves_before, 0);

            let payment = mint_test_sui(1_000_000_000, &mut scenario);
            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            let reserves_after = bonding_curve::real_sui_reserves_for_test(&curve);
            assert!(reserves_after > 0, 0);
            assert!(reserves_after < 1_000_000_000, 1);
            assert!(reserves_after >= 985_000_000, 2);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_fees_split_correctly_between_platform_and_creator() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));

            let gross_sui    = 10_000_000_000u64;
            let payment      = mint_test_sui(gross_sui, &mut scenario);

            let treasury_before = treasury::balance_mist(&treasury);
            let vault_before    = creator_vault::balance_mist(&vault);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            let treasury_after = treasury::balance_mist(&treasury);
            let vault_after    = creator_vault::balance_mist(&vault);

            let expected_platform = gross_sui * 80 / 10_000;
            let expected_creator  = gross_sui * 20 / 10_000;

            std::unit_test::assert_eq!(treasury_after - treasury_before, expected_platform);
            std::unit_test::assert_eq!(vault_after - vault_before, expected_creator);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_curve_progress_starts_at_zero() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        std::unit_test::assert_eq!(bonding_curve::curve_progress_bps(&curve), 0);
        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_curve_progress_increases_with_buys() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(420_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            let progress = bonding_curve::curve_progress_bps(&curve);
            assert!(progress > 0, 0);
            assert!(progress < 10_000, 1);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_is_ready_to_graduate_when_threshold_met() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            bonding_curve::set_real_sui_reserves_for_test(&mut curve, 4_200_000_000_000);

            assert!(bonding_curve::is_ready_to_graduate(&curve), 0);

            ts::return_shared(curve);
        };
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EZeroAmount)]
    fun test_buy_zero_amount_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
        let mut vault    = ts::take_shared<CreatorVault>(&scenario);
        let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
        let payment      = mint_test_sui(0, &mut scenario);
        let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);

        trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));

        ts::return_shared(creator_registry);
        clock::destroy_for_testing(clock);
        ts::return_shared(curve);
        ts::return_shared(treasury);
        ts::return_shared(vault);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EInsufficientOutput)]
    fun test_buy_slippage_protection() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
        let mut vault    = ts::take_shared<CreatorVault>(&scenario);
        let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
        let payment      = mint_test_sui(1_000_000_000, &mut scenario);

        let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
        trading::buy(&mut curve, payment, 999_999_999_999_999_999, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
        ts::return_shared(creator_registry);

        clock::destroy_for_testing(clock);
        ts::return_shared(curve);
        ts::return_shared(treasury);
        ts::return_shared(vault);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EAlreadyGraduated)]
    fun test_buy_after_graduation_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));

            bonding_curve::set_real_sui_reserves_for_test(&mut curve, 4_200_000_000_000);
            bonding_curve::set_graduated_for_test(&mut curve, true);

            let payment = mint_test_sui(1_000_000_000, &mut scenario);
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
    fun test_multiple_sequential_buys_monotonically_increase_price() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        let buy_amount = 1_000_000_000u64;
        let mut last_price = 0u64;

        let mut i = 0;
        while (i < 5) {
            ts::next_tx(&mut scenario, BUYER1);
            {
                let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
                let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
                let mut vault    = ts::take_shared<CreatorVault>(&scenario);
                let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
                let payment      = mint_test_sui(buy_amount, &mut scenario);

                let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

                let new_price = bonding_curve::spot_price_mist(&curve);
                assert!(new_price > last_price, i);
                last_price = new_price;

                clock::destroy_for_testing(clock);
                ts::return_shared(curve);
                ts::return_shared(treasury);
                ts::return_shared(vault);
            };
            i = i + 1;
        };
        ts::end(scenario);
    }

    // --- Pure function tests for calculate_tokens_out / calculate_sui_out ---

    #[test]
    fun test_calculate_tokens_out_basic() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        let tokens_out = bonding_curve::calculate_tokens_out(&curve, 1_000_000_000);
        assert!(tokens_out > 0, 0);
        assert!(tokens_out < 1_000_000_000_000_000_000, 1);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EZeroAmount)]
    fun test_calculate_tokens_out_zero_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        bonding_curve::calculate_tokens_out(&curve, 0);
        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_calculate_tokens_out_larger_input_yields_more_output() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        let small = bonding_curve::calculate_tokens_out(&curve, 1_000_000_000);
        let large = bonding_curve::calculate_tokens_out(&curve, 10_000_000_000);
        assert!(large > small, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_calculate_sui_out_basic() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        bonding_curve::set_real_sui_reserves_for_test(&mut curve, 1_000_000_000_000);
        let sui_out = bonding_curve::calculate_sui_out(&curve, 100_000_000_000_000);
        assert!(sui_out > 0, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::bonding_curve::EZeroAmount)]
    fun test_calculate_sui_out_zero_fails() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        bonding_curve::calculate_sui_out(&curve, 0);
        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_calculate_sui_out_more_tokens_yields_more_sui() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        bonding_curve::set_real_sui_reserves_for_test(&mut curve, 5_000_000_000_000);
        let small = bonding_curve::calculate_sui_out(&curve, 50_000_000_000_000);
        let large = bonding_curve::calculate_sui_out(&curve, 500_000_000_000_000);
        assert!(large > small, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_calculate_fees_basic() {
        let (platform, creator) = bonding_curve::calculate_fees(10_000_000_000, 80, 20);
        assert!(platform == 80_000_000, 0);
        assert!(creator == 20_000_000, 1);
    }

    #[test]
    fun test_calculate_fees_zero_gross() {
        let (platform, creator) = bonding_curve::calculate_fees(0, 80, 20);
        assert!(platform == 0, 0);
        assert!(creator == 0, 1);
    }

    #[test]
    fun test_calculate_fees_max_bps() {
        let (platform, creator) = bonding_curve::calculate_fees(1_000_000_000, 10_000, 0);
        assert!(platform == 1_000_000_000, 0);
        assert!(creator == 0, 1);
    }
}
