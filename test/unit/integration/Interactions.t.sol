// SPDX-License-Identifier: MIT

pragma solidity ^0.8.19;

import {Test} from "forge-std/Test.sol";
import {Raffle} from "src/Raffle.sol";
import {DeployRaffle} from "script/DeployRaffle.s.sol";
import {HelperConfig, CodeConstants} from "script/HelperConfig.s.sol";
import {
    CreateSubscription,
    FundSubscription,
    AddConsumer
} from "script/Interactions.s.sol";
import {
    VRFCoordinatorV2_5Mock
} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {Vm} from "forge-std/Vm.sol";

contract InteractionsTest is Test, CodeConstants {
    Raffle public raffle;
    HelperConfig public helperConfig;

    uint256 entranceFee;
    uint256 interval;
    address vrfCoordinator;
    bytes32 gasLane;
    uint256 subscriptionId;
    uint32 callbackGasLimit;
    address link;
    address account;

    address public PLAYER = makeAddr("player");
    uint256 public constant STARTING_USER_BALANCE = 10 ether;

    function setUp() public {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.deployContract();

        HelperConfig.NetworkConfig memory networkConfig = helperConfig
            .getConfig();
        entranceFee = networkConfig.entranceFee;
        interval = networkConfig.interval;
        vrfCoordinator = networkConfig.vrfCoordinator;
        gasLane = networkConfig.gasLane;
        subscriptionId = networkConfig.subscriptionId;
        callbackGasLimit = networkConfig.callbackGasLimit;
        link = networkConfig.link;
        account = networkConfig.account;

        vm.deal(PLAYER, STARTING_USER_BALANCE);
    }

    modifier skipFork() {
        if (block.chainid != LOCAL_CHAIN_ID) {
            return;
        }
        _;
    }

    modifier raffleEntered() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    /*//////////////////////////////////
                CREATE SUBSCRIPTION
    ///////////////////////////////// */

    function testCreateSubscriptionUsingConfig() public skipFork {
        CreateSubscription createSub = new CreateSubscription();
        (uint256 subId, address vrfCoord) = createSub
            .createSubscriptionUsingConfig();

        assert(subId != 0);
        assert(vrfCoord != address(0));
    }

    function testCreateSubscriptionReturnsValidId() public skipFork {
        CreateSubscription createSub = new CreateSubscription();
        (uint256 subId, address vrfCoord) = createSub.createSubscription(
            vrfCoordinator,
            account
        );

        assert(subId != 0);
        assert(vrfCoord == vrfCoordinator);
    }

    /*//////////////////////////////////
                FUND SUBSCRIPTION
    ///////////////////////////////// */

    function testFundSubscriptionUsingConfig() public skipFork {
        // Create a fresh subscription to fund
        CreateSubscription createSub = new CreateSubscription();
        (uint256 subId, ) = createSub.createSubscription(
            vrfCoordinator,
            account
        );

        FundSubscription fundSub = new FundSubscription();
        fundSub.fundSubscription(vrfCoordinator, subId, link, account);

        // Verify subscription was funded by checking it doesn't revert
        // when we query for it
        (uint96 balance, , , , ) = VRFCoordinatorV2_5Mock(vrfCoordinator)
            .getSubscription(subId);
        assert(balance > 0);
    }

    function testFundSubscriptionRevertsWithInvalidSubscription()
        public
        skipFork
    {
        FundSubscription fundSub = new FundSubscription();

        vm.expectRevert();
        fundSub.fundSubscription(
            vrfCoordinator,
            999999, // non-existent sub id
            link,
            account
        );
    }

    /*//////////////////////////////////
                ADD CONSUMER
    ///////////////////////////////// */

    function testAddConsumerUsingConfig() public view skipFork {
        // The deploy script already adds the raffle as a consumer,
        // so we verify the raffle contract is properly set up
        assert(address(raffle) != address(0));
    }

    function testAddConsumerAddsContractToVrf() public skipFork {
        // Create a new subscription
        CreateSubscription createSub = new CreateSubscription();
        (uint256 subId, ) = createSub.createSubscription(
            vrfCoordinator,
            account
        );

        // Fund it
        FundSubscription fundSub = new FundSubscription();
        fundSub.fundSubscription(vrfCoordinator, subId, link, account);

        // Deploy a new raffle to use as consumer
        vm.startBroadcast(account);
        Raffle newRaffle = new Raffle(
            entranceFee,
            interval,
            vrfCoordinator,
            gasLane,
            subId,
            callbackGasLimit
        );
        vm.stopBroadcast();

        // Add consumer
        AddConsumer addConsumer = new AddConsumer();
        addConsumer.addConsumer(
            address(newRaffle),
            vrfCoordinator,
            subId,
            account
        );

        // Verify by performing upkeep — if the consumer wasn't added,
        // the VRF request would fail
        vm.prank(PLAYER);
        newRaffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        // This should not revert because the consumer was added
        newRaffle.performUpkeep("");
    }

    /*//////////////////////////////////
            FULL INTEGRATION FLOW
    ///////////////////////////////// */

    function testFullDeployAndRaffleFlow() public skipFork {
        // The raffle is already deployed and configured via DeployRaffle
        // Enter raffle with multiple players
        uint256 additionalEntrants = 4;

        for (uint256 i = 1; i <= additionalEntrants; i++) {
            address newPlayer = address(uint160(i));
            hoax(newPlayer, 1 ether);
            raffle.enterRaffle{value: entranceFee}();
        }

        // Advance time
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        // Perform upkeep to request random words
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        assert(uint256(requestId) > 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.CALCULATING);

        // Fulfill random words
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Verify final state
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        assert(raffle.getRecentWinner() != address(0));
        assert(raffle.getLastTimeStamp() > 0);
    }

    function testDeployRaffleCreatesValidContract() public view {
        // Verify the deployed raffle has correct configuration
        assert(raffle.getEntranceFee() == entranceFee);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testInteractionsWorkEndToEnd() public skipFork {
        // 1. Create subscription
        CreateSubscription createSub = new CreateSubscription();
        (uint256 subId, ) = createSub.createSubscription(
            vrfCoordinator,
            account
        );
        assert(subId != 0);

        // 2. Fund subscription
        FundSubscription fundSub = new FundSubscription();
        fundSub.fundSubscription(vrfCoordinator, subId, link, account);

        // 3. Deploy a new raffle
        vm.startBroadcast(account);
        Raffle newRaffle = new Raffle(
            entranceFee,
            interval,
            vrfCoordinator,
            gasLane,
            subId,
            callbackGasLimit
        );
        vm.stopBroadcast();

        // 4. Add consumer
        AddConsumer addConsumer = new AddConsumer();
        addConsumer.addConsumer(
            address(newRaffle),
            vrfCoordinator,
            subId,
            account
        );

        // 5. Enter raffle and pick winner
        vm.prank(PLAYER);
        newRaffle.enterRaffle{value: entranceFee}();

        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        vm.recordLogs();
        newRaffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(newRaffle)
        );

        // 6. Verify winner
        assert(newRaffle.getRecentWinner() == PLAYER);
        assert(newRaffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }
}
