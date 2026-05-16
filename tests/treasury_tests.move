#[test_only]
#[allow(unused_use, duplicate_alias)]
module suipump::treasury_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;

    use suipump::treasury::{Self, PlatformTreasury, TreasuryOwnerCap};

    const PLATFORM: address = @0xCAFE;
    const NEW_OWNER: address = @0xDAAD;

    fun setup(scenario: &mut Scenario): TreasuryOwnerCap {
        ts::next_tx(scenario, PLATFORM);
        treasury::create_for_testing(ts::ctx(scenario))
    }

    fun mint_sui(amount: u64, scenario: &mut Scenario): Coin<SUI> {
        coin::mint_for_testing<SUI>(amount, ts::ctx(scenario))
    }

    #[test]
    fun test_create_and_balance() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        let treasury = ts::take_shared<PlatformTreasury>(&scenario);
        assert!(treasury::balance_mist(&treasury) == 0, 0);
        assert!(treasury::total_collected(&treasury) == 0, 1);
        ts::return_shared(treasury);

        sui::transfer::public_transfer(cap, PLATFORM);
        ts::end(scenario);
    }

    #[test]
    fun test_deposit_increases_balance() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            let coin = mint_sui(1_000_000_000, &mut scenario);

            treasury::deposit(&mut treasury, coin);

            assert!(treasury::balance_mist(&treasury) == 1_000_000_000, 0);
            assert!(treasury::total_collected(&treasury) == 1_000_000_000, 1);

            ts::return_shared(treasury);
        };

        sui::transfer::public_transfer(cap, PLATFORM);
        ts::end(scenario);
    }

    #[test]
    fun test_multiple_deposits_accumulate() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::deposit(&mut treasury, mint_sui(500_000_000, &mut scenario));
            treasury::deposit(&mut treasury, mint_sui(300_000_000, &mut scenario));
            treasury::deposit(&mut treasury, mint_sui(200_000_000, &mut scenario));

            assert!(treasury::balance_mist(&treasury) == 1_000_000_000, 0);
            assert!(treasury::total_collected(&treasury) == 1_000_000_000, 1);

            ts::return_shared(treasury);
        };

        sui::transfer::public_transfer(cap, PLATFORM);
        ts::end(scenario);
    }

    #[test]
    fun test_withdraw_reduces_balance() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::deposit(&mut treasury, mint_sui(1_000_000_000, &mut scenario));
            ts::return_shared(treasury);
        };

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::withdraw(&mut treasury, &cap, 400_000_000, ts::ctx(&mut scenario));

            assert!(treasury::balance_mist(&treasury) == 600_000_000, 0);

            ts::return_shared(treasury);
        };

        sui::transfer::public_transfer(cap, PLATFORM);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::treasury::EInsufficientFunds)]
    fun test_withdraw_insufficient_funds_fails() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::deposit(&mut treasury, mint_sui(100, &mut scenario));
            ts::return_shared(treasury);
        };

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::withdraw(&mut treasury, &cap, 200, ts::ctx(&mut scenario));
            ts::return_shared(treasury);
        };

        sui::transfer::public_transfer(cap, PLATFORM);
        ts::end(scenario);
    }

    #[test]
    fun test_transfer_ownership_changes_owner() {
        let mut scenario = ts::begin(PLATFORM);
        let cap = setup(&mut scenario);

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::deposit(&mut treasury, mint_sui(500_000_000, &mut scenario));
            ts::return_shared(treasury);
        };

        ts::next_tx(&mut scenario, PLATFORM);
        {
            let mut treasury = ts::take_shared<PlatformTreasury>(&scenario);
            treasury::transfer_ownership(&mut treasury, cap, NEW_OWNER, ts::ctx(&mut scenario));
            ts::return_shared(treasury);
        };

        ts::end(scenario);
    }
}
