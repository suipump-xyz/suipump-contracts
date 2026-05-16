# Changelog

## v0.1.0 (2026-05-14)

- Initial deployment to Sui Testnet
- 13 modules, 75 tests, zero warnings
- Package ID: `0x1a6046b029116bb4c8bf1b3f218ced1ffefd50422ef29c1cd4dab9d65ff46f17`

### Modules

| Module | Purpose |
|--------|---------|
| `bonding_curve` | Constant-product AMM with virtual reserves |
| `creator_registry` | Creator address -> token mapping |
| `creator_vault` | Creator fee accrual and withdrawal |
| `curve_config` | Curve parameters (fee rates, thresholds) |
| `events` | All event structs |
| `factory` | Token registry, `register_token` / `register_token_for` |
| `gated_content` | Seal-gated holder content |
| `graduation` | Cetus CLMM pool creation |
| `launcher` | Entry-point token creation with OTW |
| `reputation` | On-chain creator scoring |
| `trading` | Buy/sell entry functions |
| `treasury` | Platform fee TreasuryCap management |
| `utils` | Math and helper utilities |
