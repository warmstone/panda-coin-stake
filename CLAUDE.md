# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Test Commands

```bash
forge build                          # compile contracts
forge test                           # run all tests
forge test --match-test <test_name>  # run a single test
forge test -vvv                      # run tests with full stack traces
forge fmt                            # format Solidity source
forge snapshot                       # gas snapshots
```

Use `.vscode/settings.json` for IDE Solidity remappings. The compiler is at `/home/warms/.svm/0.8.34/solc-0.8.34`.

## Architecture

This is a **Foundry** project (Solidity `^0.8.20`, EVM target: Paris) with two contracts:

- **`PandaCoin`** — Standard ERC-20 token (OpenZeppelin) with `Ownable` and an owner-only `mint()`. Deployed directly (not upgradeable).
- **`PandaCoinStake`** — Upgradeable (UUPS) multi-pool staking contract with PandaCoin rewards.

### Staking Contract Design

**Upgradeability**: Uses the OpenZeppelin UUPS proxy pattern via `ERC1967Proxy`. The implementation contract (`PandaCoinStake`) inherits `Initializable`, `AccessControlUpgradeable`, `UUPSUpgradeable`, and `PausableUpgradeable`. Ownership of PandaCoin is transferred to the proxy so the staking contract can mint rewards.

**Storage**: Uses the ERC-7201 namespace pattern (`keccak256("pandacoin.stake")`) to prevent storage collisions across upgrades. All state lives in a single `StakeStorage` struct accessed via `_s()`.

**Multi-pool model**: Each pool has its own staking token, reward rate, lock period, and start/end block. Pool 0 is reserved for ETH staking (`stTokenAddress = address(0)`). ETH pools and ERC-20 pools are mutually exclusive — `stakeETH()` only works for pool 0.

**Reward accounting**: Uses the "accumulated-per-share" pattern (`accPandaCoinPerST`). Rewards are block-based: each block, `stTokenAmount * rewardRate` PandaCoin are distributed pro-rata to stakers. Reward accumulation stops after `endBlock`.

**Two-phase unstake**: `unstake()` creates a request queued by unlock block. `withdraw()` processes all matured requests via FIFO compaction — matured entries are summed and returned, unmatured ones are compacted to the front of the array.

**Access control**:
- `DEFAULT_ADMIN_ROLE` — global pause/unpause, grant/revoke roles
- `OPERATOR_ROLE` — create/manage pools, set reward rates, pool-level pause
- `UPGRADE_ROLE` — authorize UUPS upgrades

**Pausing**: Both global (`whenNotPaused` modifier, via `PausableUpgradeable`) and per-pool. Pool pause blocks `stake`/`unstake` but not `withdraw`/`claim`.

### Dependencies

- `forge-std` v1.16.1 — test framework
- `@openzeppelin/contracts` v5.6.1 — ERC20, Ownable, ERC1967Proxy
- `@openzeppelin/contracts-upgradeable` v5.6.1 — Initializable, AccessControl, UUPS, Pausable

### Test Structure

Tests are in `test/PandaCoinStake.t.sol` and use BDD-style contract inheritance:

- `PandaCoinStakeTest` — shared `setUp()`: deploys PandaCoin, deploys the stake implementation + UUPS proxy, transfers PandaCoin ownership to the proxy, funds alice/bob, sets up operator
- Child contracts (`StakeTest`, `UnstakeTest`, `WithdrawTest`, `RewardTest`, `PauseTest`) each override `setUp()` to call `super.setUp()` then perform scenario-specific setup (e.g., creating a pool, approving tokens, initial stakes)

### Deploy Script

`script/PandaCoin.s.sol` — basic Foundry script that deploys `PandaCoin` with 1M initial supply.
