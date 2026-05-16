// suipump/sources/reputation.move
// ================================
// Creator reputation scoring system.
// Tracks ReputationScore per creator, provides pure scoring functions
// and early sell detection.
// ================================

#[allow(unused_use)]
module suipump::reputation {
    use sui::clock::Clock;

    use suipump::bonding_curve::{Self, BondingCurve};
    use suipump::creator_registry::{Self, CreatorMetrics};
    use suipump::events;

    const MAX_SCORE:           u64 = 100_000;
    const GRADUATION_BASE:     u64 = 1_000;
    const VOLUME_BONUS_MAX:    u64 = 5_000;
    const VOLUME_BONUS_DIV:    u64 = 1_000_000_000_000;
    const EARLY_SELL_PENALTY:  u64 = 500;

    public struct ReputationScore has key {
        id:    UID,
        score: u64,
    }

    public fun calculate_score(metrics: &CreatorMetrics): u64 {
        let base = creator_registry::metrics_tokens_graduated(metrics) * GRADUATION_BASE;

        let mut volume_bonus = creator_registry::metrics_total_volume_mist(metrics) / VOLUME_BONUS_DIV;
        if (volume_bonus > VOLUME_BONUS_MAX) {
            volume_bonus = VOLUME_BONUS_MAX;
        };

        let penalty = creator_registry::metrics_early_sell_flags(metrics) * EARLY_SELL_PENALTY;

        let mut score = base + volume_bonus;
        if (score > MAX_SCORE) {
            score = MAX_SCORE;
        };
        if (penalty > score) {
            0
        } else {
            score - penalty
        }
    }

    public fun check_early_sell<T>(
        curve:   &BondingCurve<T>,
        seller:  address,
    ): bool {
        if (bonding_curve::graduated(curve)) { return false };
        if (seller != bonding_curve::creator(curve)) { return false };
        true
    }

    public fun score(reputation: &ReputationScore): u64 { reputation.score }

    #[test_only]
    public fun create_for_testing(_creator: address, score_val: u64, ctx: &mut TxContext) {
        let rep = ReputationScore {
            id: object::new(ctx),
            score: score_val,
        };
        sui::transfer::share_object(rep);
    }
}
