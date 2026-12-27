================================================================================
UPGRADES-F26 — UUPS UPGRADEABLE SMART CONTRACTS (BoxV1 & BoxV2)
================================================================================

Overview
--------
Foundry project implementing a UUPS upgradeable vault/box pattern using
OpenZeppelin upgradeable contracts (Initializable, OwnableUpgradeable,
UUPSUpgradeable) and an ERC1967Proxy.

Project Structure
-----------------
src/BoxV1.sol                    Implementation v1 (version() == 1)
src/BoxV2.sol                    Implementation v2 (version() == 2, adds setNumber)
script/DeployBox.s.sol           Deploys BoxV1 and ERC1967Proxy with init calldata
script/UpgradableBox.s.sol       Deploys BoxV2 and upgrades proxy via upgradeToAndCall
test/DeployAndUpgradeTest.t.sol  Unit and upgrade tests

Key Concepts & Gotchas Learned
------------------------------
1. Constructors vs. Initializers
   - Proxy storage lives in the ERC1967Proxy, not the implementation contract.
   - Always call _disableInitializers() in the implementation constructor so the
     logic contract itself cannot be initialized directly.
   - Pass encoded initializer calldata into ERC1967Proxy at deployment time
     (passing "" reverts with ERC1967ProxyUninitialized).

2. _authorizeUpgrade Access Control
   - UUPSUpgradeable leaves _authorizeUpgrade as an internal hook.
   - In production/secure builds, override it with `onlyOwner` on BOTH BoxV1
     and BoxV2 so non-owners cannot hijack the proxy.
   - Note: If you temporarily remove `onlyOwner` in BoxV1 to demonstrate the
     missing-access-control bug, `vm.expectRevert(OwnableUnauthorizedAccount)`
     will fail because the upgrade succeeds.

3. vm.startBroadcast() vs. Foundry Unit Tests
   - Script functions containing vm.startBroadcast() use Foundry's
     DEFAULT_SENDER (0x1804c8AB1F12E6bbf3894d4083f33e07309d1f38) during tests.
   - If setUp() initializes the proxy owner to address(this) (the test
     contract), calling upgrade.upgradeBox() directly in tests will revert with
     OwnableUnauthorizedAccount unless you either:
       a) call upgradeToAndCall directly as the owner in tests, or
       b) keep vm.startBroadcast() inside run() and use a broadcast-free helper.

Commands
--------
Compile:
  forge build

Run tests:
  forge test

Run a single test with full traces:
  forge test --mt testNonOwnerCannotUpgradeBoxV2 -vvvv

Force clean recompile:
  forge test --force
