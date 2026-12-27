// SPDX-License-Identifier:MIT

pragma solidity 0.8.24;

import {Test, console2} from "forge-std/Test.sol";
import {DeployBox} from "script/DeployBox.s.sol";
import {UpgradableBox} from "script/UpgradableBox.s.sol";
import {BoxV1} from "src/BoxV1.sol";
import {BoxV2} from "src/BoxV2.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract DeployAndUpgradeTest is Test {
    DeployBox public deployer;
    UpgradableBox public upgrade;

    BoxV1 public boxV1;
    BoxV2 public boxV2;

    address public proxy;
    address public owner = makeAddr("OWNER");
    address public attacker = makeAddr("ATTACKER");

    function setUp() public {
        deployer = new DeployBox();
        upgrade = new UpgradableBox();
        proxy = deployer.run();
    }

    function testProxyStartAsBoxV1() public {
        vm.expectRevert();
        BoxV2(proxy).setNumber(7);
    }

    function testUpgrade() public {
        // proxy = upgrade.run();
        boxV2 = new BoxV2();

        upgrade.upgradeBox(proxy, address(boxV2));
        uint256 expectedValue = 2;
        assertEq(expectedValue, boxV2.version());

        BoxV2(proxy).setNumber(7);
        assertEq(BoxV2(proxy).getNumber(), 7);
    }

    function testDeploymentIsV1() public {
        DeployBox deployBox = new DeployBox();
        address deployedProxy = deployBox.run();

        uint256 expectedValue = 1;
        assertEq(expectedValue, BoxV1(deployedProxy).version());
    }

    // --- BoxV1 Tests ---

    function testBoxV1InitialState() public view {
        assertEq(BoxV1(proxy).version(), 1);
        assertEq(BoxV1(proxy).getNumber(), 0);
        assertNotEq(BoxV1(proxy).owner(), address(0));
    }

    function testBoxV1CannotBeReinitialized() public {
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        BoxV1(proxy).initialize(attacker);
    }

    function testBoxV1ImplementationCannotBeInitializedDirectly() public {
        BoxV1 logic = new BoxV1();

        vm.expectRevert(Initializable.InvalidInitialization.selector);
        logic.initialize(attacker);
    }

    function testBoxV1DoesNotHaveSetNumber() public {
        (bool ok,) = proxy.call(abi.encodeWithSignature("setNumber(uint256)", 7));
        assertFalse(ok);
    }

    // function testNonOwnerCannotUpgradeBoxV1() public {
    //     BoxV2 boxV2Impl = new BoxV2();
    //     address currentOwner = BoxV1(proxy).owner();
    //     assertNotEq(currentOwner, attacker);

    //     vm.prank(attacker);
    //     vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, attacker));
    //     BoxV1(proxy).upgradeToAndCall(address(boxV2Impl), "");
    // }

    // --- BoxV2 & Upgrade Tests ---

    function testUpgradeToBoxV2AndSetNumber() public {
        BoxV2 boxV2Impl = new BoxV2();
        upgrade.upgradeBox(proxy, address(boxV2Impl));

        assertEq(BoxV2(proxy).version(), 2);
        assertEq(BoxV2(proxy).getNumber(), 0);

        BoxV2(proxy).setNumber(7);
        assertEq(BoxV2(proxy).getNumber(), 7);
    }

    function testUpgradePreservesOwnerAndCannotReinitializeV2() public {
        address ownerBefore = BoxV1(proxy).owner();

        BoxV2 boxV2Impl = new BoxV2();
        upgrade.upgradeBox(proxy, address(boxV2Impl));

        assertEq(BoxV2(proxy).owner(), ownerBefore);

        vm.expectRevert(Initializable.InvalidInitialization.selector);
        BoxV2(proxy).initialize(attacker);
    }

    function testNonOwnerCannotUpgradeBoxV2() public {
        BoxV2 boxV2Impl = new BoxV2();

        // 1. Setup upgrade (V1 -> V2) as the actual owner (address(this))
        BoxV1(proxy).upgradeToAndCall(address(boxV2Impl), "");

        // 2. Now test that a non-owner cannot upgrade V2 -> V3
        BoxV2 boxV3Impl = new BoxV2();

        vm.prank(attacker);
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, attacker));
        BoxV2(proxy).upgradeToAndCall(address(boxV3Impl), "");
    }
}
