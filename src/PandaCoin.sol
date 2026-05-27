// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract PandaCoin is ERC20, Ownable {
    constructor(uint256 initSupply) ERC20("PandaCoin", "PDC") Ownable(msg.sender) {
        _mint(msg.sender, initSupply * 10 ** decimals());
    }

    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }
}
