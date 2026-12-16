import {HardhatUserConfig} from "hardhat/config";
import "@nomicfoundation/hardhat-toolbox";
import "@openzeppelin/hardhat-upgrades";
import "hardhat-abi-exporter";
import "hardhat-contract-sizer";
import "hardhat-storage-layout";
import "solidity-coverage";
import "@primitivefi/hardhat-dodoc";
import {SolcUserConfig} from "hardhat/types";
import "dotenv/config";

const defaultConfig: SolcUserConfig = {
  version: "0.8.28",
  settings: {
    evmVersion: "cancun",
    optimizer: {
      enabled: true,
      runs: 9999999,
      details: {
        yul: true,
      },
    },
    viaIR: true,
    outputSelection: {
      "*": {
        "*": ["storageLayout"],
      },
    },
  },
};

const mediumRunsConfig: SolcUserConfig = {
  ...defaultConfig,
  settings: {
    ...defaultConfig.settings,
    optimizer: {
      ...defaultConfig.settings.optimizer,
      // Keep the global book below the EIP-170 deployment size limit.
      runs: 1,
    },
  },
};

const config: HardhatUserConfig = {
  solidity: {
    compilers: [defaultConfig, mediumRunsConfig],
    overrides: {
      "contracts/SamWitchOrderBook.sol": mediumRunsConfig,
    },
  },
  gasReporter: {
    enabled: process.env.GAS_REPORTER == "true",
    token: "FTM",
    currency: "USD",
    gasPriceApi: "https://api.ftmscan.com/api?module=proxy&action=eth_gasPrice",
    coinmarketcap: process.env.COINMARKETCAP_API_KEY,
  },
  contractSizer: {
    alphaSort: true,
    runOnCompile: true,
    disambiguatePaths: false,
  },
  dodoc: {
    include: ["IBurnableToken.sol", "ISamWitchOrderBook.sol", "SamWitchOrderBook.sol"],
  },
  networks: {
    hardhat: {
      gasPrice: 0,
      initialBaseFeePerGas: 0,
      blockGasLimit: 30000000,
      allowUnlimitedContractSize: true,
    },
    localhost: {
      url: process.env.LOCAL_RPC ?? "http://127.0.0.1:8545",
      accounts: process.env.PRIVATE_KEY ? [process.env.PRIVATE_KEY] : "remote",
    },
    ...(process.env.FANTOM_RPC && process.env.PRIVATE_KEY
      ? {fantom: {url: process.env.FANTOM_RPC, accounts: [process.env.PRIVATE_KEY]}}
      : {}),
    ...(process.env.FANTOM_TESTNET_RPC && process.env.PRIVATE_KEY
      ? {fantom_testnet: {url: process.env.FANTOM_TESTNET_RPC, accounts: [process.env.PRIVATE_KEY]}}
      : {}),
    ...(process.env.FANTOM_SONIC_TESTNET_RPC && process.env.PRIVATE_KEY
      ? {fantom_sonic_testnet: {url: process.env.FANTOM_SONIC_TESTNET_RPC, accounts: [process.env.PRIVATE_KEY]}}
      : {}),
  },
  etherscan: {
    apiKey: process.env.ETHERSCAN_API_KEY,
  },
  abiExporter: {
    path: "./data/abi",
    runOnCompile: true,
    clear: true,
    flat: true,
    spacing: 2,
    format: "json",
    except: ["/interfaces", "/test", "@openzeppelin", "BokkyPooBahsRedBlackTreeLibrary.sol"],
  },
};

export default config;
