// suipump/sources/creator_registry.move
// ========================================
// Creator registry — tracks CreatorMetrics per creator address.
// Split from factory.move for single-responsibility.
// ========================================

#[allow(duplicate_alias)]
module suipump::creator_registry {
    use sui::object::UID;
    use sui::table::{Self, Table};
    use sui::tx_context::TxContext;

    public struct CreatorMetrics has copy, store, drop {
        tokens_created:     u64,
        tokens_graduated:   u64,
        total_volume_mist:  u64,
        early_sell_flags:   u64,
    }

    public struct CreatorRegistry has key {
        id:      UID,
        metrics: Table<address, CreatorMetrics>,
    }

    public fun create_registry(ctx: &mut TxContext): CreatorRegistry {
        CreatorRegistry {
            id:      object::new(ctx),
            metrics: table::new(ctx),
        }
    }

    public fun update_creator_metrics(
        registry:      &mut CreatorRegistry,
        creator:       address,
        volume_to_add: u64,
        graduated:     bool,
        early_sell:    bool,
    ) {
        if (!table::contains(&registry.metrics, creator)) {
            table::add(&mut registry.metrics, creator, CreatorMetrics {
                tokens_created:     1,
                tokens_graduated:   0,
                total_volume_mist:  volume_to_add,
                early_sell_flags:   0,
            });
        } else {
            let metrics = table::borrow_mut(&mut registry.metrics, creator);
            metrics.tokens_created = metrics.tokens_created + 1;
            metrics.total_volume_mist = metrics.total_volume_mist + volume_to_add;
            if (graduated) {
                metrics.tokens_graduated = metrics.tokens_graduated + 1;
            };
            if (early_sell) {
                metrics.early_sell_flags = metrics.early_sell_flags + 1;
            };
        };
    }

    public fun creator_metrics(
        registry: &CreatorRegistry,
        creator:  address,
    ): CreatorMetrics {
        if (table::contains(&registry.metrics, creator)) {
            *table::borrow(&registry.metrics, creator)
        } else {
            CreatorMetrics {
                tokens_created:     0,
                tokens_graduated:   0,
                total_volume_mist:  0,
                early_sell_flags:   0,
            }
        }
    }

    public fun metrics_tokens_created(metrics: &CreatorMetrics): u64 { metrics.tokens_created }
    public fun metrics_tokens_graduated(metrics: &CreatorMetrics): u64 { metrics.tokens_graduated }
    public fun metrics_total_volume_mist(metrics: &CreatorMetrics): u64 { metrics.total_volume_mist }
    public fun metrics_early_sell_flags(metrics: &CreatorMetrics): u64 { metrics.early_sell_flags }

    public fun share_registry(registry: CreatorRegistry) {
        sui::transfer::share_object(registry);
    }

    entry fun add_creator_registry(ctx: &mut TxContext) {
        let registry = CreatorRegistry {
            id:      object::new(ctx),
            metrics: table::new(ctx),
        };
        sui::transfer::share_object(registry);
    }

    #[test_only]
    public fun create_metrics_for_test(
        tokens_created: u64,
        tokens_graduated: u64,
        total_volume_mist: u64,
        early_sell_flags: u64,
    ): CreatorMetrics {
        CreatorMetrics {
            tokens_created,
            tokens_graduated,
            total_volume_mist,
            early_sell_flags,
        }
    }
}
