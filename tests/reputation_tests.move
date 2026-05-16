#[test_only]
#[allow(unused_use, duplicate_alias)]
module suipump::reputation_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, TreasuryCap, Coin};
    use sui::sui::SUI;
    use sui::coin_registry::{Self, CoinRegistry};
    use sui::transfer;
    use suipump::reputation::{Self, ReputationScore};
    use suipump::creator_registry::{Self, CreatorMetrics, CreatorRegistry};
    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::curve_config::{Self, CurveConfig};

    const CREATOR: address = @0xBEEF;
    const BUYER:   address = @0xA001;

    public struct TESTTOKEN has key, store { id: sui::object::UID }

    #[test]
    fun test_calculate_score_zero_for_new_creator() {
        let metrics = creator_registry::create_metrics_for_test(1, 0, 0, 0);
        let score = reputation::calculate_score(&metrics);
        assert!(score == 0, 0);
    }

    #[test]
    fun test_calculate_score_with_graduation() {
        let metrics = creator_registry::create_metrics_for_test(1, 1, 2_000_000_000_000_000, 0);
        let score = reputation::calculate_score(&metrics);
        assert!(score == 3000, 0);
    }

    #[test]
    fun test_calculate_score_with_early_sell_penalty() {
        let metrics = creator_registry::create_metrics_for_test(1, 1, 1_000_000_000_000_000, 2);
        let score = reputation::calculate_score(&metrics);
        assert!(score == 1000, 0);
    }

    #[test]
    fun test_calculate_score_floor_at_zero() {
        let metrics = creator_registry::create_metrics_for_test(0, 0, 0, 10);
        let score = reputation::calculate_score(&metrics);
        assert!(score == 0, 0);
    }

    #[test]
    fun test_calculate_score_volume_bonus_capped() {
        let metrics = creator_registry::create_metrics_for_test(5, 5, 5_000_000_000_000_000, 0);
        let score = reputation::calculate_score(&metrics);
        let expected = 5000 + 5000;
        assert!(score == expected, 0);
    }

    fun create_coin(scenario: &mut Scenario): TreasuryCap<TESTTOKEN> {
        ts::next_tx(scenario, @0x0);
        let registry = coin_registry::create_coin_data_registry_for_testing(ts::ctx(scenario));
        coin_registry::share_for_testing(registry);

        ts::next_tx(scenario, CREATOR);
        let mut coin_reg = ts::take_shared<CoinRegistry>(scenario);
        let (initializer, treasury_cap) = coin_registry::new_currency<TESTTOKEN>(
            &mut coin_reg,
            6,
            b"TEST".to_string(),
            b"Test Token".to_string(),
            b"".to_string(),
            b"".to_string(),
            ts::ctx(scenario),
        );
        let metadata_cap = initializer.finalize(ts::ctx(scenario));
        transfer::public_transfer(metadata_cap, CREATOR);
        ts::return_shared(coin_reg);
        treasury_cap
    }

    #[test]
    fun test_check_early_sell_creator_sells_before_graduation() {
        let mut scenario = ts::begin(CREATOR);
        ts::next_tx(&mut scenario, CREATOR);
        curve_config::init_for_testing(ts::ctx(&mut scenario));

        let treasury_cap = create_coin(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        let curve_config = ts::take_shared<CurveConfig>(&scenario);
        bonding_curve::create_for_testing(
            treasury_cap, CREATOR, &curve_config, ts::ctx(&mut scenario),
        );
        ts::return_shared(curve_config);

        ts::next_tx(&mut scenario, CREATOR);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        let is_early = reputation::check_early_sell(&curve, CREATOR);
        assert!(is_early == true, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_check_early_sell_not_creator() {
        let mut scenario = ts::begin(CREATOR);
        ts::next_tx(&mut scenario, CREATOR);
        curve_config::init_for_testing(ts::ctx(&mut scenario));

        let treasury_cap = create_coin(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        let curve_config = ts::take_shared<CurveConfig>(&scenario);
        bonding_curve::create_for_testing(
            treasury_cap, CREATOR, &curve_config, ts::ctx(&mut scenario),
        );
        ts::return_shared(curve_config);

        ts::next_tx(&mut scenario, BUYER);
        let curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);

        let is_early = reputation::check_early_sell(&curve, BUYER);
        assert!(is_early == false, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }

    #[test]
    fun test_check_early_sell_after_graduation() {
        let mut scenario = ts::begin(CREATOR);
        ts::next_tx(&mut scenario, CREATOR);
        curve_config::init_for_testing(ts::ctx(&mut scenario));

        let treasury_cap = create_coin(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        let curve_config = ts::take_shared<CurveConfig>(&scenario);
        bonding_curve::create_for_testing(
            treasury_cap, CREATOR, &curve_config, ts::ctx(&mut scenario),
        );
        ts::return_shared(curve_config);

        ts::next_tx(&mut scenario, CREATOR);
        let mut curve = ts::take_shared<BondingCurve<TESTTOKEN>>(&scenario);
        bonding_curve::set_graduated_for_test(&mut curve, true);

        let is_early = reputation::check_early_sell(&curve, CREATOR);
        assert!(is_early == false, 0);

        ts::return_shared(curve);
        ts::end(scenario);
    }
}
