// suipump/sources/treasury.move
// ==============================
// Platform fee sink — receives 0.8% of all trade volume.
// Owner-controlled withdrawal. Future: governance, buybacks.
// ==============================

#[allow(duplicate_alias)]
module suipump::treasury {
    use sui::object::UID;
    use sui::coin::{Self, Coin};
    use sui::sui::SUI;
    use sui::balance::{Self, Balance};

    const EInsufficientFunds: u64 = 2;

    public struct PlatformTreasury has key {
        id:             UID,
        balance:        Balance<SUI>,
        owner:          address,
        total_collected: u64,
    }

    public struct TreasuryOwnerCap has key, store {
        id: UID,
    }

    public(package) fun create(owner: address, ctx: &mut TxContext): TreasuryOwnerCap {
        let treasury = PlatformTreasury {
            id:              object::new(ctx),
            balance:         balance::zero<SUI>(),
            owner,
            total_collected: 0,
        };
        sui::transfer::share_object(treasury);
        TreasuryOwnerCap { id: object::new(ctx) }
    }

    public(package) fun deposit(treasury: &mut PlatformTreasury, fee: Coin<SUI>) {
        let amount = coin::value(&fee);
        balance::join(&mut treasury.balance, coin::into_balance(fee));
        treasury.total_collected = treasury.total_collected + amount;
    }

    public fun withdraw(
        treasury: &mut PlatformTreasury,
        _cap:     &TreasuryOwnerCap,
        amount:   u64,
        ctx:      &mut TxContext,
    ) {
        assert!(balance::value(&treasury.balance) >= amount, EInsufficientFunds);
        let coin = coin::from_balance(
            balance::split(&mut treasury.balance, amount), ctx
        );
        sui::transfer::public_transfer(coin, treasury.owner);
    }

    public fun transfer_ownership(
        treasury: &mut PlatformTreasury,
        cap:      TreasuryOwnerCap,
        new_owner: address,
        _ctx:     &mut TxContext,
    ) {
        treasury.owner = new_owner;
        sui::transfer::public_transfer(cap, new_owner);
    }

    public fun balance_mist(treasury: &PlatformTreasury): u64 {
        balance::value(&treasury.balance)
    }

    public fun total_collected(treasury: &PlatformTreasury): u64 {
        treasury.total_collected
    }

    #[test_only]
    public fun create_for_testing(ctx: &mut TxContext): TreasuryOwnerCap {
        create(@0xCAFE, ctx)
    }
}