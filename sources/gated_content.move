module suipump::gated_content {
    use sui::coin::{Self, Coin};
    use std::string::String;
    use suipump::events;

    const EInsufficientBalance: u64 = 0;

    public struct ChatOwnerCap has key, store {
        id: UID,
    }

    public struct ChatConfig has key {
        id: UID,
        creator: address,
        coin_type: String,
        min_balance: u64,
    }

    entry fun seal_approve_chat<T>(
        _id: vector<u8>,
        config: &ChatConfig,
        coin: &Coin<T>,
        ctx: &TxContext,
    ) {
        let balance = coin::value(coin);
        assert!(balance >= config.min_balance, EInsufficientBalance);
        events::emit_chat_access_approved(
            ctx.sender(), config.coin_type, std::string::utf8(_id), 0,
        );
    }

    entry fun create_chat_config(
        creator: address,
        coin_type: String,
        min_balance: u64,
        ctx: &mut TxContext,
    ) {
        let config = ChatConfig {
            id: object::new(ctx),
            creator,
            coin_type,
            min_balance,
        };
        let cap = ChatOwnerCap { id: object::new(ctx) };
        transfer::transfer(config, creator);
        transfer::transfer(cap, creator);
        events::emit_chat_config_created(creator, coin_type, min_balance, 0);
    }

    entry fun update_threshold(
        config: &mut ChatConfig,
        _cap: &ChatOwnerCap,
        new_min_balance: u64,
    ) {
        let old = config.min_balance;
        config.min_balance = new_min_balance;
        events::emit_threshold_updated(config.creator, old, new_min_balance, 0);
    }

    #[test_only]
    public fun create_chat_config_for_testing(
        creator: address,
        coin_type: String,
        min_balance: u64,
        ctx: &mut TxContext,
    ): (ChatConfig, ChatOwnerCap) {
        (
            ChatConfig {
                id: object::new(ctx),
                creator,
                coin_type,
                min_balance,
            },
            ChatOwnerCap { id: object::new(ctx) },
        )
    }

    #[test_only]
    public fun delete_chat_config_for_testing(config: ChatConfig) {
        let ChatConfig { id, creator: _, coin_type: _, min_balance: _ } = config;
        object::delete(id);
    }

    #[test_only]
    public fun delete_owner_cap_for_testing(cap: ChatOwnerCap) {
        let ChatOwnerCap { id } = cap;
        object::delete(id);
    }

    #[test_only]
    public fun min_balance_for_test(config: &ChatConfig): u64 {
        config.min_balance
    }
}