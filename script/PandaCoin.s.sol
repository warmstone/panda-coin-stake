// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {PandaCoin} from "../src/PandaCoin.sol";

contract PandaCoinScript is Script {
    PandaCoin public pandaCoin;

    function setUp() public {}

    function run() public {
        vm.startBroadcast();

        pandaCoin = new PandaCoin(1_000_000 ether);

        vm.stopBroadcast();
    }
}
