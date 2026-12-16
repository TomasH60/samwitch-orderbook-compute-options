import {ethers} from "hardhat";

async function main() {
  const bookAddress = process.env.ORDERBOOK_ADDRESS;
  const option = process.env.OPTION_ADDRESS;
  if (!bookAddress || !option) throw new Error("Set ORDERBOOK_ADDRESS and OPTION_ADDRESS");
  const tokenId = BigInt(process.env.TOKEN_ID ?? "0");
  const tick = BigInt(process.env.PRICE_TICK ?? "1");
  const minQuantity = BigInt(process.env.MIN_QUANTITY ?? "1");
  const book = await ethers.getContractAt("SamWitchOrderBook", bookAddress);
  await (await book.setTokenIdInfos(option, [tokenId], [{tick, minQuantity}])).wait();
  console.log("Configured", option, "token ID", tokenId.toString());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
