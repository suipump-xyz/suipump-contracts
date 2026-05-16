#[test_only]
#[allow(unused_use, duplicate_alias)]
module suipump::gated_content_tests {
    use sui::test_scenario::{Self as ts, Scenario};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;

    use suipump::gated_content::{Self, ChatConfig, ChatOwnerCap};

    const CREATOR: address = @0xBEEF;
    const HOLDER:  address = @0xA001;
    const POOR:    address = @0xA002;
    const THRESHOLD: u64 = 1000;

    fun mint_sui(amount: u64, scenario: &mut Scenario): Coin<SUI> {
        coin::mint_for_testing<SUI>(amount, ts::ctx(scenario))
    }

    #[test]
    fun test_approve_with_sufficient_balance() {
        let mut scenario = ts::begin(CREATOR);

        ts::next_tx(&mut scenario, CREATOR);
        let (config, _cap) = gated_content::create_chat_config_for_testing(
            CREATOR, b"TEST".to_string(), THRESHOLD, ts::ctx(&mut scenario),
        );

        ts::next_tx(&mut scenario, HOLDER);
        {
            let coin = mint_sui(THRESHOLD, &mut scenario);
            gated_content::seal_approve_chat<SUI>(
                b"chat_room_1", &config, &coin, ts::ctx(&mut scenario),
            );
            coin::burn_for_testing(coin);
        };

        gated_content::delete_owner_cap_for_testing(_cap);
        gated_content::delete_chat_config_for_testing(config);
        ts::end(scenario);
    }

    #[test]
    fun test_approve_with_excess_balance() {
        let mut scenario = ts::begin(CREATOR);

        ts::next_tx(&mut scenario, CREATOR);
        let (config, _cap) = gated_content::create_chat_config_for_testing(
            CREATOR, b"TEST".to_string(), THRESHOLD, ts::ctx(&mut scenario),
        );

        ts::next_tx(&mut scenario, HOLDER);
        {
            let coin = mint_sui(THRESHOLD * 10, &mut scenario);
            gated_content::seal_approve_chat<SUI>(
                b"chat_room_1", &config, &coin, ts::ctx(&mut scenario),
            );
            coin::burn_for_testing(coin);
        };

        gated_content::delete_owner_cap_for_testing(_cap);
        gated_content::delete_chat_config_for_testing(config);
        ts::end(scenario);
    }

    #[test]
    #[expected_failure(abort_code = suipump::gated_content::EInsufficientBalance)]
    fun test_reject_insufficient_balance() {
        let mut scenario = ts::begin(CREATOR);

        ts::next_tx(&mut scenario, CREATOR);
        let (config, _cap) = gated_content::create_chat_config_for_testing(
            CREATOR, b"TEST".to_string(), THRESHOLD, ts::ctx(&mut scenario),
        );

        ts::next_tx(&mut scenario, POOR);
        {
            let coin = mint_sui(THRESHOLD - 1, &mut scenario);
            gated_content::seal_approve_chat<SUI>(
                b"chat_room_1", &config, &coin, ts::ctx(&mut scenario),
            );
            coin::burn_for_testing(coin);
        };

        gated_content::delete_owner_cap_for_testing(_cap);
        gated_content::delete_chat_config_for_testing(config);
        ts::end(scenario);
    }

    #[test]
    fun test_create_then_update_threshold() {
        let mut scenario = ts::begin(CREATOR);

        ts::next_tx(&mut scenario, CREATOR);
        let (mut config, cap) = gated_content::create_chat_config_for_testing(
            CREATOR, b"TEST".to_string(), THRESHOLD, ts::ctx(&mut scenario),
        );

        assert!(gated_content::min_balance_for_test(&config) == THRESHOLD, 0);

        ts::next_tx(&mut scenario, CREATOR);
        gated_content::update_threshold(&mut config, &cap, THRESHOLD * 2);
        assert!(gated_content::min_balance_for_test(&config) == THRESHOLD * 2, 1);

        gated_content::delete_owner_cap_for_testing(cap);
        gated_content::delete_chat_config_for_testing(config);
        ts::end(scenario);
    }

    #[test]
    fun test_different_coin_type_not_required() {
        let mut scenario = ts::begin(CREATOR);

        ts::next_tx(&mut scenario, CREATOR);
        let (config, _cap) = gated_content::create_chat_config_for_testing(
            CREATOR, b"TEST".to_string(), THRESHOLD, ts::ctx(&mut scenario),
        );

        ts::next_tx(&mut scenario, HOLDER);
        {
            let coin = mint_sui(THRESHOLD, &mut scenario);
            gated_content::seal_approve_chat<SUI>(
                b"chat_room_1", &config, &coin, ts::ctx(&mut scenario),
            );
            coin::burn_for_testing(coin);
        };

        gated_content::delete_owner_cap_for_testing(_cap);
        gated_content::delete_chat_config_for_testing(config);
        ts::end(scenario);
    }
}