#[test_only]
#[allow(unused_use, duplicate_alias, unused_const, unused_let_mut)]
module suipump::trading_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::clock;
    use sui::coin_registry::{Self};
    use sui::transfer;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::treasury::{Self, PlatformTreasury};
    use suipump::creator_vault::{Self, CreatorVault};
    use suipump::trading;
    use suipump::factory::Self;
    use suipump::creator_registry::{Self, CreatorRegistry};
    use suipump::curve_config::{Self, CurveConfig};

    const PLATFORM: address = @0xCAFE;
    const CREATOR:  address = @0xBEEF;
    const BUYER1:   address = @0xA001;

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

    #[test]
    fun test_buy_platform_fee_is_80_bps() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let gross = 100_000_000_000u64;
            let treasury_before = treasury::balance_mist(&treasury);
            let payment        = mint_test_sui(gross, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            let treasury_after = treasury::balance_mist(&treasury);
            std::unit_test::assert_eq!(
                treasury_after - treasury_before,
                gross * 80 / 10_000
            );

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_buy_creator_fee_is_20_bps() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let gross = 100_000_000_000u64;
            let vault_before  = creator_vault::balance_mist(&vault);
            let payment       = mint_test_sui(gross, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            let vault_after = creator_vault::balance_mist(&vault);
            std::unit_test::assert_eq!(
                vault_after - vault_before,
                gross * 20 / 10_000
            );

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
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
            let payment      = mint_test_sui(10_000_000_000, &mut scenario);

            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(
                &mut curve, payment, 0,
                &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario)
            );
            ts::return_shared(creator_registry);

            let real_sui = bonding_curve::real_sui_reserves(&curve);
            let real_tok = bonding_curve::real_token_reserves(&curve);
            assert!(real_sui > 0, 0);
            assert!(real_tok < 1_073_000_191_000_000_000u64, 1);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_sell_decreases_price_via_trading() {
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
    fun test_sell_reserves_update_correctly() {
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

            let reserves_before = bonding_curve::real_sui_reserves(&curve);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);

            ts::next_tx(&mut scenario, BUYER1);
            let mut tokens = ts::take_from_sender<Coin<TESTTOKEN>>(&scenario);
            let tokens_val = coin::value(&tokens);
            let half = coin::split(&mut tokens, tokens_val / 2, ts::ctx(&mut scenario));

            let mut curve2    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury2 = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault2    = ts::take_shared<CreatorVault>(&scenario);
            let clock2        = clock::create_for_testing(ts::ctx(&mut scenario));

            let mut creator_registry2 = ts::take_shared<CreatorRegistry>(&scenario);
            trading::sell(&mut curve2, half, 0, &mut treasury2, &mut vault2, &mut creator_registry2, &clock2, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry2);

            let reserves_after = bonding_curve::real_sui_reserves(&curve2);
            assert!(reserves_after < reserves_before, 0);

            clock::destroy_for_testing(clock2);
            sui::transfer::public_transfer(tokens, BUYER1);
            ts::return_shared(curve2);
            ts::return_shared(treasury2);
            ts::return_shared(vault2);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_second_buyer_increments_trade_count() {
        let mut scenario = ts::begin(PLATFORM);
        setup_platform(&mut scenario);
        create_test_curve(&mut scenario);

        ts::next_tx(&mut scenario, BUYER1);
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

        ts::next_tx(&mut scenario, @0xB001);
        {
            let mut curve    = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let mut vault    = ts::take_shared<CreatorVault>(&scenario);
            let clock        = clock::create_for_testing(ts::ctx(&mut scenario));
            let payment      = mint_test_sui(1_000_000_000, &mut scenario);
            let mut creator_registry = ts::take_shared<CreatorRegistry>(&scenario);
            trading::buy(&mut curve, payment, 0, &mut treasury, &mut vault, &mut creator_registry, &clock, ts::ctx(&mut scenario));
            ts::return_shared(creator_registry);

            std::unit_test::assert_eq!(bonding_curve::total_trades(&curve), 2);
            std::unit_test::assert_eq!(bonding_curve::buy_count(&curve), 2);
            std::unit_test::assert_eq!(bonding_curve::sell_count(&curve), 0);

            clock::destroy_for_testing(clock);
            ts::return_shared(curve);
            ts::return_shared(treasury);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }
}
