// suipump/sources/events.move
// ============================
// All event structs for SuiPump.
// Every state change emits exactly one event.
// The backend indexer subscribes to all of these.
// ============================

#[allow(duplicate_alias)]
module suipump::events {
    use sui::event;
    use std::string::String;
    use std::option;

    public struct TokenCreated has copy, drop {
        curve_id:        ID,
        coin_type:       String,
        creator:         address,
        name:            String,
        symbol:          String,
        walrus_blob_id:  String,
        ts:              u64,
    }

    public struct TokenGraduated has copy, drop {
        curve_id:             ID,
        coin_type:            String,
        cetus_pool_id:        ID,
        deepbook_pool_id:     option::Option<ID>,
        final_reserves_mist:  u64,
        ts:                   u64,
    }

    public struct TokenBought has copy, drop {
        curve_id:              ID,
        coin_type:             String,
        buyer:                 address,
        sui_in_mist:           u64,
        tokens_out:            u64,
        platform_fee_mist:     u64,
        creator_fee_mist:      u64,
        new_price_mist:        u64,
        new_real_sui_reserves: u64,
        curve_progress_bps:    u64,
        ts:                    u64,
    }

    public struct TokenSold has copy, drop {
        curve_id:              ID,
        coin_type:             String,
        seller:                address,
        tokens_in:             u64,
        sui_out_mist:          u64,
        platform_fee_mist:     u64,
        creator_fee_mist:      u64,
        new_price_mist:        u64,
        new_real_sui_reserves: u64,
        curve_progress_bps:    u64,
        ts:                    u64,
    }

    public struct CreatorFeesClaimed has copy, drop {
        creator:     address,
        amount_mist: u64,
        ts:          u64,
    }

    public struct SplitConfigUpdated has copy, drop {
        creator:        address,
        num_recipients: u64,
        ts:             u64,
    }

    public fun emit_token_created(
        curve_id:       ID,
        coin_type:      String,
        creator:        address,
        name:           String,
        symbol:         String,
        walrus_blob_id: String,
        ts:             u64,
    ) {
        event::emit(TokenCreated {
            curve_id, coin_type, creator, name, symbol, walrus_blob_id, ts
        });
    }

    public fun emit_token_bought(
        curve_id:              ID,
        coin_type:             String,
        buyer:                 address,
        sui_in_mist:           u64,
        tokens_out:            u64,
        platform_fee_mist:     u64,
        creator_fee_mist:      u64,
        new_price_mist:        u64,
        new_real_sui_reserves: u64,
        curve_progress_bps:    u64,
        ts:                    u64,
    ) {
        event::emit(TokenBought {
            curve_id, coin_type, buyer, sui_in_mist, tokens_out,
            platform_fee_mist, creator_fee_mist, new_price_mist,
            new_real_sui_reserves, curve_progress_bps, ts,
        });
    }

    public fun emit_token_sold(
        curve_id:              ID,
        coin_type:             String,
        seller:                address,
        tokens_in:             u64,
        sui_out_mist:          u64,
        platform_fee_mist:     u64,
        creator_fee_mist:      u64,
        new_price_mist:        u64,
        new_real_sui_reserves: u64,
        curve_progress_bps:    u64,
        ts:                    u64,
    ) {
        event::emit(TokenSold {
            curve_id, coin_type, seller, tokens_in, sui_out_mist,
            platform_fee_mist, creator_fee_mist, new_price_mist,
            new_real_sui_reserves, curve_progress_bps, ts,
        });
    }

    public fun emit_token_graduated(
        curve_id:            ID,
        coin_type:           String,
        cetus_pool_id:       ID,
        deepbook_pool_id:    option::Option<ID>,
        final_reserves_mist: u64,
        ts:                  u64,
    ) {
        event::emit(TokenGraduated {
            curve_id, coin_type, cetus_pool_id, deepbook_pool_id,
            final_reserves_mist, ts,
        });
    }

    public fun emit_creator_fees_claimed(creator: address, amount_mist: u64, ts: u64) {
        event::emit(CreatorFeesClaimed { creator, amount_mist, ts });
    }

    public struct LiquidityLocked has copy, drop {
        curve_id:        ID,
        coin_type:       String,
        sui_amount_mist: u64,
        token_amount:    u64,
        ts:              u64,
    }

    public struct ReputationUpdated has copy, drop {
        creator:   address,
        new_score: u64,
        reason:    String,
        ts:        u64,
    }

    public fun emit_liquidity_locked(
        curve_id:        ID,
        coin_type:       String,
        sui_amount_mist: u64,
        token_amount:    u64,
        ts:              u64,
    ) {
        event::emit(LiquidityLocked {
            curve_id, coin_type, sui_amount_mist, token_amount, ts
        });
    }

    public fun emit_split_config_updated(
        creator: address,
        num_recipients: u64,
        ts: u64,
    ) {
        event::emit(SplitConfigUpdated { creator, num_recipients, ts });
    }

    public fun emit_reputation_updated(
        creator:   address,
        new_score: u64,
        reason:    String,
        ts:        u64,
    ) {
        event::emit(ReputationUpdated { creator, new_score, reason, ts });
    }

    // ── Gated content events ──

    public struct ChatConfigCreated has copy, drop {
        creator:    address,
        coin_type:  String,
        min_balance: u64,
        ts:         u64,
    }

    public struct ThresholdUpdated has copy, drop {
        creator:         address,
        old_min_balance: u64,
        new_min_balance: u64,
        ts:              u64,
    }

    public struct ChatAccessApproved has copy, drop {
        user:        address,
        coin_type:   String,
        chat_room_id: String,
        ts:          u64,
    }

    public fun emit_chat_config_created(
        creator:    address,
        coin_type:  String,
        min_balance: u64,
        ts:         u64,
    ) {
        event::emit(ChatConfigCreated { creator, coin_type, min_balance, ts });
    }

    public fun emit_threshold_updated(
        creator:         address,
        old_min_balance: u64,
        new_min_balance: u64,
        ts:              u64,
    ) {
        event::emit(ThresholdUpdated { creator, old_min_balance, new_min_balance, ts });
    }

    public fun emit_chat_access_approved(
        user:        address,
        coin_type:   String,
        chat_room_id: String,
        ts:          u64,
    ) {
        event::emit(ChatAccessApproved { user, coin_type, chat_room_id, ts });
    }
}