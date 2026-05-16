<p align="center">
  <img src="assets/banner.svg" alt="SuiPump Contracts" width="100%" />
</p>

<br/>

<div align="center">

# SuiPump Move Contracts

**Token lifecycle operating system — on-chain contracts for Sui**

[![Sui](https://img.shields.io/badge/Sui-1.71.1-10B981?style=flat)](https://sui.io)
[![Move](https://img.shields.io/badge/Move-2024.beta-10B981?style=flat)](https://move-language.github.io/move/)
[![Tests](https://img.shields.io/badge/tests-75/75-10B981?style=flat)](https://github.com/suipump-xyz/suipump-contracts#-ci-status)
[![License](https://img.shields.io/badge/license-MIT-10B981?style=flat)](LICENSE)
[![Status](https://img.shields.io/badge/status-Testnet-10B981?style=flat)](https://testnet.suiscan.xyz/object/0x1a6046b029116bb4c8bf1b3f218ced1ffefd50422ef29c1cd4dab9d65ff46f17)

</div>

<br/>

SuiPump is the first token lifecycle operating system purpose-built for Sui's object-centric execution model. These Move smart contracts power the entire platform — from token creation to bonding curve trading to Cetus CLMM graduation.

<br/>

## Quick Start

```bash
# Build all modules
sui move build

# Run all tests (75/75 pass, zero warnings)
sui move test
```

**Prerequisites:** [Sui CLI](https://docs.sui.io/guides/developer/install-sui) `>= 1.71.1` with `--default-move-edition 2024.beta`

<br/>

## Deployed Addresses (Testnet)

| Contract | Object ID |
|----------|-----------|
| Package ID | `0x1a6046b029116bb4c8bf1b3f218ced1ffefd50422ef29c1cd4dab9d65ff46f17` |
| Token Registry (Factory) | `0x6974dfeb78c1d9fcf6ef02ac96988dc2c966ecc3e5fcb3ec78a4942218bf9cc6` |
| Platform Treasury | `0xb6f454435d60e1914c68f5d7493fd1ca0d7c2dc8b6ec297e360f41103d21b9bb` |
| Upgrade Cap | `0x0a9778c506837a8cbfc2c35059a24ccc46746a021a259805903052f5f8569d0a` |
| Deployer | `0xa02a2b3bfd8de3ca63b5c393eea71b080686f53f434ba8c41db4116ab6e2444d` |

> View on [Sui Explorer (Testnet)](https://testnet.suiscan.xyz/object/0x1a6046b029116bb4c8bf1b3f218ced1ffefd50422ef29c1cd4dab9d65ff46f17)

<br/>

## Module Architecture

```
contracts/
├── sources/
│   ├── bonding_curve.move    ← Constant-product AMM with virtual reserves
│   ├── creator_registry.move ← Creator address -> token mapping
│   ├── creator_vault.move    ← Creator fee accrual and withdrawal
│   ├── curve_config.move     ← Curve parameters
│   ├── events.move           ← All event structs
│   ├── factory.move          ← Token registry and registration
│   ├── gated_content.move    ← Seal-gated holder content
│   ├── graduation.move       ← Cetus CLMM pool creation trigger
│   ├── launcher.move         ← OTW token creation entry points
│   ├── reputation.move       ← On-chain creator scoring
│   ├── trading.move          ← Buy/sell entry functions
│   ├── treasury.move         ← Platform fee management
│   └── utils.move            ← Math and helper utilities
└── tests/
    ├── bonding_curve_tests.move
    ├── creator_vault_tests.move
    ├── events_tests.move
    ├── gated_content_tests.move
    ├── graduation_tests.move
    ├── launcher_tests.move
    ├── reputation_tests.move
    ├── trading_tests.move
    └── treasury_tests.move
```

<br/>

## Architecture Principles

All contracts follow Sui-native patterns:

| Pattern | Implementation |
|---------|---------------|
| One object per module | Each module defines one struct with `key` ability |
| Capability-based auth | One capability struct per module, transferred once at init |
| Pure functions | Composable utility functions (no `&mut` unless needed) |
| Coin by value | `Coin<T>` passed as value, not reference |
| Separate create/share | `init` creates capabilities; separate entry function shares objects |
| u128 intermediates | All math uses `u256` intermediates to prevent overflow |
| Rich events | Every state change emits exactly one typed event |

<br/>

## Token Lifecycle

| Stage | Module | What Happens |
|-------|--------|-------------|
| 1. Creation | `launcher` + `factory` | OTW-based `create_currency` → `BondingCurve` shared object |
| 2. Trading | `trading` + `bonding_curve` | Buy/sell against constant-product AMM with virtual reserves |
| 3. Graduation | `graduation` + `bonding_curve` | Auto-trigger at threshold, Cetus CLMM pool creation |
| 4. Reputation | `reputation` | On-chain scoring, early sell detection |
| 5. Gated Content | `gated_content` | Seal-encrypted holder-only content |

<br/>

## Key Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `VIRTUAL_SUI_RESERVES_MIST` | `30,000,000,000` | 30 SUI virtual reserves |
| `VIRTUAL_TOKEN_RESERVES` | `1,073,000,191,000,000,000` | Virtual token reserves |
| `TOTAL_SUPPLY` | `1,000,000,000,000,000,000` | 1B tokens (18 decimals) |
| `GRADUATION_THRESHOLD_MIST` | `4,200,000,000,000` | 4,200 SUI market cap threshold |
| `PLATFORM_FEE_BPS` | `80` | 0.8% platform fee |
| `CREATOR_FEE_BPS` | `20` | 0.2% creator fee |

<br/>

## Events

Every state change emits a typed event. Backend indexers subscribe to these:

| Event | Emitted By | Data |
|-------|-----------|------|
| `TokenCreated` | `factory` | curve_id, coin_type, creator, name, symbol |
| `TokenBought` | `trading` | curve_id, buyer, sui_amount, token_amount |
| `TokenSold` | `trading` | curve_id, seller, sui_amount, token_amount |
| `TokenGraduated` | `graduation` | curve_id, coin_type, cetus_pool_id |
| `LiquidityLocked` | `graduation` | curve_id, sui_locked, token_locked |
| `CreatorFeesClaimed` | `creator_vault` | creator, amount |
| `ReputationUpdated` | `reputation` | address, score, tier |
| `SplitConfigUpdated` | `curve_config` | platform_bps, creator_bps, creator_bps |

<br/>

## CI Status

The test suite runs on every push and PR via GitHub Actions:

```
Test result: OK. Total tests: 75; passed: 75; failed: 0
Total number of linter warnings suppressed: 5 (unique lints: 1)
```

<br/>

## Contributing

```bash
git clone https://github.com/suipump-xyz/suipump-contracts.git
cd contracts
sui move build
sui move test
```

See [CONTRIBUTING.md](./CONTRIBUTING.md) for branch naming and PR checklist.

<br/>

## License

MIT © 2026 SuiPump

<br/>

<p align="center">
  <sub>Built on <a href="https://sui.io">Sui</a>.
  Powered by <a href="https://www.walrus.xyz">Walrus</a>,
  <a href="https://cetus.zone">Cetus</a>,
  <a href="https://suins.io">SuiNS</a>, and
  <a href="https://enoki.mystenlabs.com">Enoki</a>.</sub>
</p>
