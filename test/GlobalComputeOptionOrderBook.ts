import {getBookFactory} from "../scripts/bookFactory";
import {loadFixture, time} from "@nomicfoundation/hardhat-toolbox/network-helpers";
import {ethers, upgrades} from "hardhat";
import {expect} from "chai";
import {OrderSide} from "../scripts/helpers";

const TOKEN_ZERO = 0n;
const HIGH_TOKEN_ID = 70_000n;

async function fixture() {
  const [registry, provider, buyer] = await ethers.getSigners();
  const usdc = await ethers.deployContract("TestERC20");
  const marketA = await ethers.deployContract("TestERC1155NoRoyalty");
  const marketB = await ethers.deployContract("TestERC1155NoRoyalty");
  const expiry = BigInt(await time.latest()) + 3600n;
  const tradingEnd = expiry - 300n;
  for (const market of [marketA, marketB]) {
    await market.setMarketTerms(await usdc.getAddress(), expiry, 100_000);
  }

  const Book = await getBookFactory();
  const book = await upgrades.deployProxy(
    Book,
    [registry.address, await usdc.getAddress(), ethers.ZeroAddress, 0, 0, 100],
    {kind: "uups", unsafeAllow: ["external-library-linking"]},
  );
  const bookAddress = await book.getAddress();
  const a = await marketA.getAddress();
  const b = await marketB.getAddress();
  await book.registerMarket(a, tradingEnd);
  await book.registerMarket(b, tradingEnd);
  await book.setTokenIdInfos(
    a,
    [TOKEN_ZERO, HIGH_TOKEN_ID],
    [
      {tick: 1, minQuantity: 1},
      {tick: 1, minQuantity: 1},
    ],
  );
  await book.setTokenIdInfos(b, [TOKEN_ZERO], [{tick: 1, minQuantity: 1}]);
  await marketA.connect(provider).setApprovalForAll(bookAddress, true);
  await marketB.connect(provider).setApprovalForAll(bookAddress, true);
  await usdc.mint(buyer.address, 1_000_000);
  await usdc.connect(buyer).approve(bookAddress, 1_000_000);
  return {registry, provider, buyer, usdc, marketA, marketB, book, a, b, tradingEnd};
}

describe("Global compute option orderbook", function () {
  it("separates identical token IDs across option contracts and transfers each collection", async function () {
    const {provider, buyer, marketA, marketB, book, a, b} = await loadFixture(fixture);
    await marketA.connect(provider).mintSpecificId(TOKEN_ZERO, 2);
    await marketB.connect(provider).mintSpecificId(TOKEN_ZERO, 2);
    await book.connect(provider).limitOrders([
      {side: OrderSide.Sell, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1},
      {side: OrderSide.Sell, option: b, tokenId: TOKEN_ZERO, price: 20, quantity: 1},
    ]);
    expect(await book.getLowestAsk(a, TOKEN_ZERO)).to.equal(10);
    expect(await book.getLowestAsk(b, TOKEN_ZERO)).to.equal(20);

    await book.connect(buyer).limitOrders([
      {side: OrderSide.Buy, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1},
      {side: OrderSide.Buy, option: b, tokenId: TOKEN_ZERO, price: 20, quantity: 1},
    ]);
    expect(await marketA.balanceOf(buyer.address, TOKEN_ZERO)).to.equal(1);
    expect(await marketB.balanceOf(buyer.address, TOKEN_ZERO)).to.equal(1);
    expect(await book.getLowestAsk(a, TOKEN_ZERO)).to.equal(0);
    expect(await book.getLowestAsk(b, TOKEN_ZERO)).to.equal(0);
  });

  it("claims a resting bid for token ID zero and a token ID over 65535", async function () {
    const {provider, buyer, marketA, book, a} = await loadFixture(fixture);
    await marketA.connect(provider).mintSpecificId(TOKEN_ZERO, 1);
    await marketA.connect(provider).mintSpecificId(HIGH_TOKEN_ID, 1);
    await book.connect(buyer).limitOrders([
      {side: OrderSide.Buy, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1},
      {side: OrderSide.Buy, option: a, tokenId: HIGH_TOKEN_ID, price: 20, quantity: 1},
    ]);
    await book.connect(provider).limitOrders([
      {side: OrderSide.Sell, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1},
      {side: OrderSide.Sell, option: a, tokenId: HIGH_TOKEN_ID, price: 20, quantity: 1},
    ]);
    expect((await book.nftsClaimable([1, 2])).map(Number)).to.deep.equal([1, 1]);
    await book.connect(buyer).claimNFTs([1, 2]);
    expect(await marketA.balanceOf(buyer.address, TOKEN_ZERO)).to.equal(1);
    expect(await marketA.balanceOf(buyer.address, HIGH_TOKEN_ID)).to.equal(1);
  });

  it("stops trading at the market cutoff while allowing cancellation and claims", async function () {
    const {provider, buyer, marketA, book, a, tradingEnd} = await loadFixture(fixture);
    await marketA.connect(provider).mintSpecificId(TOKEN_ZERO, 2);
    await book
      .connect(provider)
      .limitOrders([{side: OrderSide.Sell, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1}]);
    await time.increaseTo(tradingEnd);
    await expect(
      book
        .connect(buyer)
        .marketOrder({side: OrderSide.Buy, option: a, tokenId: TOKEN_ZERO, quantity: 1, totalCost: 10}),
    ).to.be.revertedWithCustomError(book, "TradingClosed");
    await expect(
      book
        .connect(provider)
        .limitOrders([{side: OrderSide.Sell, option: a, tokenId: TOKEN_ZERO, price: 10, quantity: 1}]),
    ).to.be.revertedWithCustomError(book, "TradingClosed");
    await book.connect(provider).cancelOrders([1], [{side: OrderSide.Sell, option: a, tokenId: TOKEN_ZERO, price: 10}]);
    expect(await marketA.balanceOf(provider.address, TOKEN_ZERO)).to.equal(2);
  });

  it("rejects unregistered markets and unauthorized registration", async function () {
    const {provider, buyer, book, b} = await loadFixture(fixture);
    const unregistered = await ethers.deployContract("TestERC1155NoRoyalty");
    await expect(
      book.connect(provider).registerMarket(await unregistered.getAddress(), BigInt(await time.latest()) + 10n),
    ).to.be.revertedWithCustomError(book, "NotRegistry");
    await expect(
      book.connect(buyer).marketOrder({
        side: OrderSide.Buy,
        option: await unregistered.getAddress(),
        tokenId: TOKEN_ZERO,
        quantity: 1,
        totalCost: 10,
      }),
    ).to.be.revertedWithCustomError(book, "UnregisteredMarket");
    expect(await book.getLowestAsk(b, TOKEN_ZERO)).to.equal(0);
  });
});
