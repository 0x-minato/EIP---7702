// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

import {Counter} from "../src/Counter.sol";
import {Simple7702Account} from "../src/Simple7702Account.sol";

contract Simple7702AccountTest is Test {
    uint256 internal constant AUTHORITY_PK = 0xA11CE;

    Simple7702Account internal implementation;
    Counter internal counter;

    address payable internal authority;
    address internal sponsor;

    function setUp() external {
        authority = payable(vm.addr(AUTHORITY_PK));
        sponsor = makeAddr("sponsor");

        implementation = new Simple7702Account();
        counter = new Counter();

        vm.etch(authority, address(implementation).code);
    }

    function test_executeWithValidSignature() external {
        bytes memory callData = abi.encodeCall(Counter.increment, ());
        uint256 deadline = block.timestamp + 1 hours;

        bytes memory signature = _sign(authority, 0, deadline, callData);

        vm.prank(sponsor);
        (bool ok,) = authority.call(
            abi.encodeCall(Simple7702Account.execute, (address(counter), 0, callData, deadline, signature))
        );

        assertTrue(ok, "execution should succeed");
        assertEq(counter.number(), 1, "counter should increment");
        assertEq(Simple7702Account(payable(authority)).nonce(), 1, "nonce should advance");
    }

    function test_replayIsRejected() external {
        bytes memory callData = abi.encodeCall(Counter.increment, ());
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory signature = _sign(authority, 0, deadline, callData);

        vm.prank(sponsor);
        (bool ok1,) = authority.call(
            abi.encodeCall(Simple7702Account.execute, (address(counter), 0, callData, deadline, signature))
        );
        assertTrue(ok1, "first execution should succeed");

        vm.prank(sponsor);
        (bool ok2,) = authority.call(
            abi.encodeCall(Simple7702Account.execute, (address(counter), 0, callData, deadline, signature))
        );
        assertFalse(ok2, "replay should fail");
    }

    function test_expiredSignatureIsRejected() external {
        bytes memory callData = abi.encodeCall(Counter.increment, ());
        uint256 deadline = block.timestamp + 10;
        bytes memory signature = _sign(authority, 0, deadline, callData);

        vm.warp(block.timestamp + 11);

        vm.prank(sponsor);
        (bool ok,) = authority.call(
            abi.encodeCall(Simple7702Account.execute, (address(counter), 0, callData, deadline, signature))
        );
        assertFalse(ok, "expired signature should fail");
    }

    function _sign(address signer, uint256 opNonce, uint256 deadline, bytes memory callData)
        internal
        view
        returns (bytes memory signature)
    {
        bytes32 opHash = implementation.getOperationHash(
            signer, address(counter), 0, callData, opNonce, deadline, block.chainid
        );
        bytes32 digest = implementation.toEthSignedMessageHash(opHash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(AUTHORITY_PK, digest);
        signature = abi.encodePacked(r, s, v);
    }
}
