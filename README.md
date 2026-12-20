# DocCare Blockchain

Transparent healthcare financial assistance donation system built with Solidity, Truffle, Ganache, Web3.js, and Bootstrap.

## Project Structure

```text
doccare-blockchain/
├── contracts/
│   └── DocCareFunding.sol
├── migrations/
│   └── 1_deploy_doccare.js
├── test/
│   └── doccare_funding.test.js
├── client/
│   └── index.html
├── truffle-config.js
├── package.json
└── README.md
```

## Setup & Execution

1. **Install dependencies**
   ```bash
   npm install
   ```

2. **Start Ganache**
   ```bash
   npx ganache --server.port 7545 --chain.chainId 1337
   ```

3. **Compile Solidity**
   ```bash
   npx truffle compile
   ```

4. **Deploy smart contract**
   ```bash
   npx truffle migrate --reset --network development
   ```

5. **Run automated tests**
   ```bash
   npx truffle test
   ```

6. **Run frontend**
   ```bash
   npx http-server . -p 8080
   ```
   Open `http://localhost:8080/client/` and connect MetaMask to your local Ganache network (`http://127.0.0.1:7545`, Chain ID `1337`).

## Privacy Note

Patient names, diagnoses, and medical records are never stored on-chain. Only verified document hashes (e.g., IPFS CIDs or SHA-256 digests) and ETH transaction records are stored on the blockchain.
