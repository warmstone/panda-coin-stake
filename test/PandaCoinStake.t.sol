// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {PandaCoin} from "../src/PandaCoin.sol";
import {PandaCoinStake, IPandaCoinMint} from "../src/PandaCoinStake.sol";

contract PandaCoinStakeTest is Test {
    PandaCoin public pandaCoin;
    PandaCoinStake public stake;

    address public alice = address(0x1000);
    address public bob = address(0x2000);
    address public operator = address(0x3000);

    uint256 constant INIT_SUPPLY = 1_000_000 ether;
    uint256 constant REWARD_RATE = 0.01 ether;
    uint256 constant LOCK_BLOCKS = 100;

    function setUp() public virtual {
        pandaCoin = new PandaCoin(INIT_SUPPLY / 1 ether);

        // 通过 UUPS 代理部署质押合约
        PandaCoinStake impl = new PandaCoinStake();
        ERC1967Proxy proxy = new ERC1967Proxy(
            address(impl),
            abi.encodeCall(PandaCoinStake.initialize, IPandaCoinMint(address(pandaCoin)))
        );
        stake = PandaCoinStake(payable(address(proxy)));

        // 质押合约（代理地址）获得 mint 权限
        pandaCoin.transferOwnership(address(stake));

        // 给 alice 和 bob 转币
        pandaCoin.transfer(alice, 1000 ether);
        pandaCoin.transfer(bob, 1000 ether);

        // 授权 operator
        stake.grantRole(stake.OPERATOR_ROLE(), operator);
        vm.startPrank(operator);
    }
}

contract PoolManagementTest is PandaCoinStakeTest {
    function test_CreatePool() public {
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);

        PandaCoinStake.Pool memory pool = stake.getPool(0);
        assertEq(pool.stTokenAddress, address(pandaCoin));
        assertEq(pool.rewardRate, REWARD_RATE);
        assertEq(pool.lockBlocks, LOCK_BLOCKS);
        assertTrue(pool.exists);
    }

    function test_CreatePool_RevertIfNotOperator() public {
        vm.stopPrank();
        vm.prank(alice);
        vm.expectRevert();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
    }

    function test_CreatePool_RevertEndBlockBeforeStart() public {
        vm.expectRevert("startBlock must be before endBlock");
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, 100, 50);
    }
}

contract StakeTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
        vm.stopPrank();
    }

    function test_Stake() public {
        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(0, 100 ether);

        assertEq(stake.stakingBalance(0, alice), 100 ether);

        PandaCoinStake.Pool memory pool = stake.getPool(0);
        assertEq(pool.stTokenAmount, 100 ether);
    }

    function test_Stake_RevertIfNoApprove() public {
        vm.prank(alice);
        vm.expectRevert();
        stake.stake(0, 100 ether);
    }

    function test_Stake_RevertIfPaused() public {
        vm.startPrank(operator);
        stake.pausePool(0);
        vm.stopPrank();

        vm.prank(alice);
        vm.expectRevert();
        stake.stake(0, 100 ether);
    }
}

contract UnstakeTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(0, 100 ether);
    }

    function test_Unstake_CreatesRequest() public {
        vm.prank(alice);
        stake.unstake(0, 50 ether);

        assertEq(stake.stakingBalance(0, alice), 50 ether);

        (uint256 locked, uint256 withdrawable) = stake.withdrawAmount(0, alice);
        assertEq(locked, 50 ether);
        assertEq(withdrawable, 0);
    }

    function test_Unstake_RevertExceedsBalance() public {
        vm.prank(alice);
        vm.expectRevert("insufficient stake");
        stake.unstake(0, 200 ether);
    }
}

contract WithdrawTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(0, 100 ether);
        vm.prank(alice);
        stake.unstake(0, 50 ether);
    }

    function test_Withdraw_RevertBeforeUnlock() public {
        vm.prank(alice);
        vm.expectRevert("no matured unstake requests");
        stake.withdraw(0);
    }

    function test_Withdraw_AfterUnlock() public {
        vm.roll(block.number + LOCK_BLOCKS + 1);

        uint256 balanceBefore = pandaCoin.balanceOf(alice);
        vm.prank(alice);
        stake.withdraw(0);

        assertEq(pandaCoin.balanceOf(alice), balanceBefore + 50 ether);
    }
}

contract RewardTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        stake.createPool(address(pandaCoin), REWARD_RATE, 50, block.number, block.number + 10000);
        vm.stopPrank();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(0, 100 ether);
    }

    function test_PendingReward_Accumulates() public {
        vm.roll(block.number + 10);

        uint256 expected = 100 ether * 10 * REWARD_RATE / 1 ether;
        uint256 actual = stake.pendingReward(0, alice);
        assertApproxEqRel(actual, expected, 1e16);
    }

    function test_Claim() public {
        vm.roll(block.number + 10);

        uint256 totalSupplyBefore = pandaCoin.totalSupply();

        vm.prank(alice);
        stake.claim(0);

        uint256 expected = 100 ether * 10 * REWARD_RATE / 1 ether;
        // Alice 质押了 100 ether，余额只剩 900 ether，claim 后 = 900 + reward
        assertApproxEqRel(pandaCoin.balanceOf(alice), 900 ether + expected, 1e16);
        assertGt(pandaCoin.totalSupply(), totalSupplyBefore);
    }
}

contract PauseTest is PandaCoinStakeTest {
    function setUp() public override {
        super.setUp();
        stake.createPool(address(pandaCoin), REWARD_RATE, LOCK_BLOCKS, block.number, block.number + 10000);
        vm.stopPrank();
    }

    function test_GlobalPause_BlocksStake() public {
        // DEFAULT_ADMIN_ROLE 在 initialize 时给了测试合约本身
        stake.globalPause();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        vm.expectRevert();
        stake.stake(0, 100 ether);
    }

    function test_GlobalUnpause_RestoresStake() public {
        stake.globalPause();
        stake.globalUnpause();

        vm.prank(alice);
        pandaCoin.approve(address(stake), 100 ether);
        vm.prank(alice);
        stake.stake(0, 100 ether);

        assertEq(stake.stakingBalance(0, alice), 100 ether);
    }
}