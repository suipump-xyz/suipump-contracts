#[test_only]
#[allow(unused_use, duplicate_alias)]
module suipump::creator_vault_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;

    use suipump::creator_vault::{Self, CreatorVault, CreatorOwnerCap};

    const CREATOR: address = @0xBEEF;

    fun setup(scenario: &mut Scenario) {
        ts::next_tx(scenario, CREATOR);
        creator_vault::create_vault_for_testing_without_cap(CREATOR, ts::ctx(scenario));
    }

    fun setup_with_cap(scenario: &mut Scenario): CreatorOwnerCap {
        ts::next_tx(scenario, CREATOR);
        creator_vault::create_for_testing(CREATOR, ts::ctx(scenario))
    }

    fun mint_sui(amount: u64, scenario: &mut Scenario): Coin<SUI> {
        coin::mint_for_testing<SUI>(amount, ts::ctx(scenario))
    }

    #[test]
    fun test_create_vault() {
        let mut scenario = ts::begin(CREATOR);
        setup(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        let vault = ts::take_shared<CreatorVault>(&scenario);
        assert!(creator_vault::creator(&vault) == CREATOR, 0);
        assert!(creator_vault::balance_mist(&vault) == 0, 1);
        assert!(creator_vault::total_earned(&vault) == 0, 2);
        ts::return_shared(vault);
        ts::end(scenario);
    }

    #[test]
    fun test_deposit_increases_balance() {
        let mut scenario = ts::begin(CREATOR);
        setup(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::deposit(&mut vault, mint_sui(1_000_000_000, &mut scenario));
            assert!(creator_vault::balance_mist(&vault) == 1_000_000_000, 0);
            assert!(creator_vault::total_earned(&vault) == 1_000_000_000, 1);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_deposit_multiple_times_accumulates() {
        let mut scenario = ts::begin(CREATOR);
        setup(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::deposit(&mut vault, mint_sui(400_000_000, &mut scenario));
            creator_vault::deposit(&mut vault, mint_sui(600_000_000, &mut scenario));
            assert!(creator_vault::balance_mist(&vault) == 1_000_000_000, 0);
            assert!(creator_vault::total_earned(&vault) == 1_000_000_000, 1);
            ts::return_shared(vault);
        };
        ts::end(scenario);
    }

    #[test]
    fun test_claim_fees_no_split_sends_to_creator() {
        let mut scenario = ts::begin(CREATOR);
        let cap = setup_with_cap(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::deposit(&mut vault, mint_sui(1_000_000_000, &mut scenario));
            ts::return_shared(vault);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let clock = sui::clock::create_for_testing(ts::ctx(&mut scenario));
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::claim_fees(&mut vault, &cap, &clock, ts::ctx(&mut scenario));
            assert!(creator_vault::balance_mist(&vault) == 0, 0);
            sui::clock::destroy_for_testing(clock);
            ts::return_shared(vault);
        };
        creator_vault::delete_owner_cap_for_testing(cap);
        ts::end(scenario);
    }

    #[test]
    fun test_claim_zero_fees_does_not_abort() {
        let mut scenario = ts::begin(CREATOR);
        let cap = setup_with_cap(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let clock = sui::clock::create_for_testing(ts::ctx(&mut scenario));
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::claim_fees(&mut vault, &cap, &clock, ts::ctx(&mut scenario));
            assert!(creator_vault::balance_mist(&vault) == 0, 0);
            sui::clock::destroy_for_testing(clock);
            ts::return_shared(vault);
        };
        creator_vault::delete_owner_cap_for_testing(cap);
        ts::end(scenario);
    }

    #[test]
    fun test_claim_requires_owner_cap() {
        let mut scenario = ts::begin(CREATOR);
        let cap = setup_with_cap(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::deposit(&mut vault, mint_sui(500_000_000, &mut scenario));
            ts::return_shared(vault);
        };

        ts::next_tx(&mut scenario, CREATOR);
        {
            let clock = sui::clock::create_for_testing(ts::ctx(&mut scenario));
            let mut vault = ts::take_shared<CreatorVault>(&scenario);
            creator_vault::claim_fees(&mut vault, &cap, &clock, ts::ctx(&mut scenario));
            assert!(creator_vault::balance_mist(&vault) == 0, 0);
            sui::clock::destroy_for_testing(clock);
            ts::return_shared(vault);
        };
        creator_vault::delete_owner_cap_for_testing(cap);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::creator_vault::EInvalidSplitTotal)]
    fun test_set_split_config_validates_total_bps() {
        let mut scenario = ts::begin(CREATOR);
        let cap = setup_with_cap(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let clock = sui::clock::create_for_testing(ts::ctx(&mut scenario));
            let mut vault = ts::take_shared<CreatorVault>(&scenario);

            creator_vault::set_split_config(
                &mut vault,
                &cap,
                vector[@0xA001, @0xA002],
                vector[3000u64, 3000u64],
                &clock,
                ts::ctx(&mut scenario),
            );

            sui::clock::destroy_for_testing(clock);
            ts::return_shared(vault);
        };
        creator_vault::delete_owner_cap_for_testing(cap);
        ts::end(scenario);
    }

    #[test]
    fun test_set_split_config_succeeds_with_valid_bps() {
        let mut scenario = ts::begin(CREATOR);
        let cap = setup_with_cap(&mut scenario);

        ts::next_tx(&mut scenario, CREATOR);
        {
            let clock = sui::clock::create_for_testing(ts::ctx(&mut scenario));
            let mut vault = ts::take_shared<CreatorVault>(&scenario);

            creator_vault::set_split_config(
                &mut vault,
                &cap,
                vector[@0xA001, @0xA002, @0xA003],
                vector[5000u64, 3000u64, 2000u64],
                &clock,
                ts::ctx(&mut scenario),
            );

            sui::clock::destroy_for_testing(clock);
            ts::return_shared(vault);
        };
        creator_vault::delete_owner_cap_for_testing(cap);
        ts::end(scenario);
    }
}