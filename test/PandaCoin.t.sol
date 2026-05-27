// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {PandaCoin} from "../src/PandaCoin.sol";

contract PandaCoinTest is Test {
    PandaCoin public pandaCoin;

    function setUp() public {
        pandaCoin = new PandaCoin(1_000_000 ether);
    }
}
