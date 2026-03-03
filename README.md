# Foundry Smart Contract Lottery

A provably fair, decentralized raffle/lottery smart contract built with Foundry and Chainlink VRF v2.5.

## About

This project implements a trustless lottery system where:

- Users enter the raffle by paying an entrance fee
- After a configurable time interval, a random winner is automatically selected using **Chainlink VRF v2.5**
- The winner receives the entire prize pool
- **Chainlink Automation** (`checkUpkeep` / `performUpkeep`) enables fully automated drawings

## Getting Started

### Prerequisites

- [Git](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)
- [Foundry](https://getfoundry.sh/)

### Installation

```bash
git clone https://github.com/surya00008/foundry-smart-contract-lottery.git
cd foundry-smart-contract-lottery
make install
```

### Build

```bash
make build
```

### Test

```bash
make test
```

## Deploy

### Deploy to Sepolia

1. Create a `.env` file:

```
SEPOLIA_RPC_URL=<your_sepolia_rpc_url>
ETHERSCAN_API_KEY=<your_etherscan_api_key>
```

2. Import your wallet:

```bash
cast wallet import default --interactive
```

3. Deploy:

```bash
make deploy-sepolia
```

## Project Structure

```
.
├── src/
│   └── Raffle.sol              # Main lottery contract
├── script/
│   ├── DeployRaffle.s.sol      # Deployment script
│   ├── HelperConfig.s.sol      # Network configuration
│   └── Interactions.s.sol      # Create subscription, fund, add consumer
├── test/
│   └── unit/
│       ├── RaffleTest.t.sol    # Unit tests
│       └── integration/
│           └── Interactions.t.sol  # Integration tests
├── Makefile
└── foundry.toml
```

## Key Concepts

- **Chainlink VRF v2.5** — Verifiable Random Function for provably fair randomness
- **Chainlink Automation** — Automated upkeep for triggering raffle draws
- **CEI Pattern** — Checks, Effects, Interactions pattern for reentrancy safety

## Built With

- [Foundry](https://getfoundry.sh/) — Smart contract development framework
- [Chainlink VRF v2.5](https://docs.chain.link/vrf) — On-chain verifiable randomness
- [Solmate](https://github.com/transmissions11/solmate) — Gas-optimized contracts

## License

MIT
