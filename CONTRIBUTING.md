# Contributing to SuiPump Contracts

## Branch Naming

Use the format `agent-<number>-<short-description>` (e.g. `agent-0-bonding-curve`).

## PR Checklist

- [ ] `sui move build` passes with zero warnings
- [ ] `sui move test` passes 100%
- [ ] All new modules have complete test coverage
- [ ] Events emitted on every state change
- [ ] Capability-based auth pattern followed (cap transferred once, stored)
- [ ] No hardcoded addresses in source code
- [ ] `deployed.json` updated with new object IDs if deploying

## Code Style

- One object with `key` ability per module
- One capability struct for auth
- Pure functions for composability
- `Coin` passed by value
- Separate create-and-share pattern
- `u128` math intermediates
