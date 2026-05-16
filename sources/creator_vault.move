// suipump/sources/creator_vault.move
// ===================================
// Per-creator fee vault — receives 0.2% of all trade volume.
// Supports multi-wallet fee splitting (up to 10 addresses).
// Creators can claim at any time.
// ===================================

#[allow(duplicate_alias, unused_mut_parameter)]
module suipump::creator_vault {
    use sui::object::{Self, UID};
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::balance::{Self, Balance};
    use sui::clock::{Self, Clock};
    use suipump::events;

    const ETooManySplits:      u64 = 3;
    const EInvalidSplitTotal:  u64 = 4;
    const EInvalidSplitBps:    u64 = 5;

    const MAX_SPLITS:          u64 = 10;
    const BPS_DENOMINATOR:     u64 = 10_000;

    public struct SplitEntry has copy, drop, store {
        recipient: address,
        bps:       u64,
    }

    public struct CreatorOwnerCap has key, store {
        id: UID,
    }

    public struct CreatorVault has key {
        id:           UID,
        creator:      address,
        balance:      Balance<SUI>,
        split_config: vector<SplitEntry>,
        total_earned: u64,
    }

    public(package) fun create(creator: address, ctx: &mut TxContext): CreatorOwnerCap {
        let vault = CreatorVault {
            id:           object::new(ctx),
            creator,
            balance:      balance::zero<SUI>(),
            split_config: vector<SplitEntry>[],
            total_earned: 0,
        };
        sui::transfer::share_object(vault);
        CreatorOwnerCap { id: object::new(ctx) }
    }

    public(package) fun deposit(vault: &mut CreatorVault, fee: Coin<SUI>) {
        let amount = coin::value(&fee);
        balance::join(&mut vault.balance, coin::into_balance(fee));
        vault.total_earned = vault.total_earned + amount;
    }

    entry fun claim_fees(
        vault:  &mut CreatorVault,
        _cap:   &CreatorOwnerCap,
        clock:  &Clock,
        ctx:    &mut TxContext,
    ) {
        let total = balance::value(&vault.balance);
        if (total == 0) { return };

        if (vector::is_empty(&vault.split_config)) {
            let coin = coin::from_balance(
                balance::split(&mut vault.balance, total), ctx
            );
            sui::transfer::public_transfer(coin, vault.creator);
        } else {
            let mut remaining = total;
            let mut i = 0;
            while (i < vector::length(&vault.split_config)) {
                let entry = vector::borrow(&vault.split_config, i);
                let amount = if (i == vector::length(&vault.split_config) - 1) {
                    remaining
                } else {
                    ((total as u128) * ((*entry).bps as u128) / (BPS_DENOMINATOR as u128)) as u64
                };
                if (amount > 0) {
                    let coin = coin::from_balance(
                        balance::split(&mut vault.balance, amount), ctx
                    );
                    sui::transfer::public_transfer(coin, (*entry).recipient);
                    remaining = remaining - amount;
                };
                i = i + 1;
            };
        };

        events::emit_creator_fees_claimed(vault.creator, total, clock::timestamp_ms(clock));
    }

    entry fun set_split_config(
        vault:      &mut CreatorVault,
        _cap:       &CreatorOwnerCap,
        recipients: vector<address>,
        bps_values: vector<u64>,
        clock:      &Clock,
        _ctx:        &mut TxContext,
    ) {
        assert!(vector::length(&recipients) == vector::length(&bps_values), EInvalidSplitBps);
        assert!(vector::length(&recipients) <= MAX_SPLITS, ETooManySplits);

        let mut total_bps: u64 = 0;
        let mut i = 0;
        while (i < vector::length(&bps_values)) {
            total_bps = total_bps + *vector::borrow(&bps_values, i);
            i = i + 1;
        };
        assert!(total_bps == BPS_DENOMINATOR, EInvalidSplitTotal);

        let mut new_config = vector<SplitEntry>[];
        let mut j = 0;
        while (j < vector::length(&recipients)) {
            vector::push_back(&mut new_config, SplitEntry {
                recipient: *vector::borrow(&recipients, j),
                bps:       *vector::borrow(&bps_values, j),
            });
            j = j + 1;
        };

        vault.split_config = new_config;
        events::emit_split_config_updated(
            vault.creator, vector::length(&recipients), clock::timestamp_ms(clock)
        );
    }

    public fun creator(vault: &CreatorVault): address     { vault.creator }
    public fun balance_mist(vault: &CreatorVault): u64   { balance::value(&vault.balance) }
    public fun total_earned(vault: &CreatorVault): u64   { vault.total_earned }

    #[test_only]
    public fun create_for_testing(creator: address, ctx: &mut TxContext): CreatorOwnerCap {
        create(creator, ctx)
    }

    #[test_only]
    public fun delete_owner_cap_for_testing(cap: CreatorOwnerCap) {
        let CreatorOwnerCap { id } = cap;
        object::delete(id);
    }

    #[test_only]
    public fun create_vault_for_testing_without_cap(creator: address, ctx: &mut TxContext) {
        let cap = create(creator, ctx);
        delete_owner_cap_for_testing(cap);
    }
}