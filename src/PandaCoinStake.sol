// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract PandaCoinStake is 
    Initializable, 
    AccessControlUpgradeable, 
    UUPSUpgradeable,
    PausableUpgradeable
{

    // PandaCoin 代币地址
    IERC20 public pandaCoin;

    // 创建池子、设置 rewardRate、设置 lockBlocks、设置起止区块
    bytes32 public constant OPERATOR_ROLE = keccak256("OPERATOR_ROLE");
    // UUPS 合约升级
    bytes32 public constant UPGRADE_ROLE = keccak256("UPGRADE_ROLE");

    constructor() {
        _disableInitializers();
    }

    function initialize(IERC20 _pandaCoin) public initializer {
        __AccessControl_init();
        __Pausable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(OPERATOR_ROLE, msg.sender);
        _grantRole(UPGRADE_ROLE, msg.sender);

        setPandaCoin(_pandaCoin);
    }

    /**
     * @notice 
     * @param _pandaCoin 
     */
    function setPandaCoin(IERC20 _pandaCoin) public onlyRole(OPERATOR_ROLE) {
        pandaCoin = _pandaCoin;
    }

    function pause() external onlyRole(OPERATOR_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(OPERATOR_ROLE) {
        _unpause();
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(UPGRADE_ROLE) {}
}
