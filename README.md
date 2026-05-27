# PandaCoin Stake

Multi-pool EVM staking contract with PandaCoin mint rewards.

## Contracts

- **PandaCoin** — ERC-20 token with owner-only `mint()`
- **PandaCoinStake** — UUPS upgradeable staking contract supporting ETH and ERC-20 pools, block-based rewards, and two-phase unstake

## Quickstart

```shell
forge build     # compile
forge test      # run all tests
forge fmt       # format
```

### Run a single test

```shell
forge test --match-test <test_name> -vvv
```

## Dependencies

- Foundry + Solidity ^0.8.20
- [OpenZeppelin Contracts v5.6.1](https://github.com/OpenZeppelin/openzeppelin-contracts)
- [OpenZeppelin Contracts Upgradeable v5.6.1](https://github.com/OpenZeppelin/openzeppelin-contracts-upgradeable)

## Architecture

### PandaCoinStake

Multi-pool staking with per-pool reward rates and block-based accumulation. Pool 0 is reserved for ETH; additional pools accept ERC-20 tokens.

- **Reward accounting**: Accumulated-per-share pattern. Each pool tracks `accPandaCoinPerST` and settles pending rewards on every user action.
- **Two-phase unstake**: `unstake()` queues a request with unlock block; `withdraw()` processes matured requests after the lock period.
- **Access control**: `OPERATOR_ROLE` manages pools and rates, `UPGRADE_ROLE` authorizes contract upgrades, `DEFAULT_ADMIN_ROLE` handles global pause and role grants.
- **Storage**: ERC-7201 namespace pattern to prevent collisions across UUPS upgrades.

### Tests

BDD-style contract hierarchy in `test/PandaCoinStake.t.sol`. `PandaCoinStakeTest` provides a shared `setUp()` that deploys PandaCoin, the staking implementation + UUPS proxy, transfers ownership to the proxy, and configures test accounts. Child contracts override `setUp()` for scenario-specific state.

## Deploy

```shell
forge script script/PandaCoin.s.sol:PandaCoinScript --rpc-url <rpc_url> --private-key <key> --broadcast
```
