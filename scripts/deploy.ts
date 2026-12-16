import {getBookFactory} from "./bookFactory";
import {ethers, upgrades} from "hardhat";
import {SamWitchOrderBook} from "../typechain-types";

async function main() {
  const registry = process.env.REGISTRY_ADDRESS;
  const usdc = process.env.USDC_ADDRESS;
  if (!registry || !usdc) throw new Error("Set REGISTRY_ADDRESS and USDC_ADDRESS");
  if ((await ethers.provider.getCode(registry)) === "0x" || (await ethers.provider.getCode(usdc)) === "0x") {
    throw new Error("Registry and USDC must already be deployed on this network");
  }

  const [deployer] = await ethers.getSigners();
  const registryContract = new ethers.Contract(
    registry,
    [
      "function USDC() view returns (address)",
      "function marketVersion() view returns (uint256)",
      "function OWNER() view returns (address)",
      "function orderBook() view returns (address)",
      "function setOrderBook(address) external",
    ],
    deployer,
  );
  const version = await registryContract.marketVersion();
  if (![5n, 6n, 7n, 8n, 9n, 10n].includes(version)) {
    throw new Error("Deploy a compute option registry with version 5, 6, 7, 8, 9, or 10 first");
  }
  if ((await registryContract.USDC()).toLowerCase() !== usdc.toLowerCase()) {
    throw new Error("USDC_ADDRESS does not match the registry's quote token");
  }
  if ((await registryContract.orderBook()) !== ethers.ZeroAddress) {
    throw new Error("The registry already has an order book");
  }

  const Book = await getBookFactory();
  const book = (await upgrades.deployProxy(Book, [registry, usdc, ethers.ZeroAddress, 0, 0, 100], {
    kind: "uups",
    unsafeAllow: ["external-library-linking"],
    timeout: 600_000,
  })) as unknown as SamWitchOrderBook;
  await book.waitForDeployment();
  console.log("Global orderbook proxy:", await book.getAddress());
  console.log("Registry:", registry);
  console.log("USDC:", usdc);
  if ((await registryContract.OWNER()).toLowerCase() === deployer.address.toLowerCase()) {
    await (await registryContract.setOrderBook(await book.getAddress())).wait();
    console.log("Connected order book to registry");
  } else {
    console.log("Call ComputeOptionRegistry.setOrderBook(proxy) from the registry owner.");
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
