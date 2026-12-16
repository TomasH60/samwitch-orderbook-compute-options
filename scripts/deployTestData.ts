import {ethers} from "hardhat";
import {OrderSide} from "./helpers";

async function main() {
  const bookAddress = process.env.ORDERBOOK_ADDRESS;
  const option = process.env.OPTION_ADDRESS;
  if (!bookAddress || !option) throw new Error("Set ORDERBOOK_ADDRESS and OPTION_ADDRESS");
  const tokenId = BigInt(process.env.TOKEN_ID ?? "0");
  const price = BigInt(process.env.ASK_PRICE ?? "1000000");
  const quantity = Number(process.env.QUANTITY ?? "1");

  const book = await ethers.getContractAt("SamWitchOrderBook", bookAddress);
  const nft = await ethers.getContractAt("IERC1155", option);
  await (await book.setTokenIdInfos(option, [tokenId], [{tick: 1, minQuantity: 1}])).wait();
  await (await nft.setApprovalForAll(bookAddress, true)).wait();
  await (await book.limitOrders([{side: OrderSide.Sell, option, tokenId, price, quantity}])).wait();
  console.log("Listed", quantity, "option(s) from", option, "token ID", tokenId.toString(), "at", price.toString());
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
