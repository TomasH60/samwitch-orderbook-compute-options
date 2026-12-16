# SWOB (SamWitchOrderBook) for ERC1155 NFTs

## Compute options fork

This fork deploys **one order book proxy shared by all option markets in a registry**. Each order identifies an ERC1155 option contract and a token ID. Bids, asks, token configuration, and claims are separated by `(option, tokenId)`, so token ID `0` in two markets cannot match. The quote asset is the registry's USDC token.

The option registry calls `registerMarket(option, tradingEnd)` when it creates a market. Trading stops at `tradingEnd`, which must be no later than the option's exercise expiry. Users can still cancel orders and claim escrowed USDC or options afterward. Buyers whose resting bids fill must claim the option before they can exercise it; set `tradingEnd` early enough to allow that transaction. Version 5 markets start without priced offers. The market calls `registerOffer(tokenId)` when a new hour/strike is first minted; the book registers it with tick 1 and minimum quantity 1, so providers can list immediately. Offers minted before connecting/registering the book must be configured by the book owner with `setTokenIdInfos(option, [tokenId], [{tick, minQuantity}])` before orders can be placed. Version 6 of the book activates primary fills for version 10 markets and preserves exercise rights through resale and escrow claims. Prices and ticks use USDC base units.

Providers deposit collateral before minting. The market locks `premium × quantity` from that balance; there is no separate bond input. Buyer purchase payments remain ordinary seller proceeds, and the book does not fund or modify mint collateral. Transfers, cancellations and resales leave the original lock unchanged. Delivery finalization is not implemented yet; expiry does not release locked collateral. Free vault balances can be withdrawn. Trading fees are rounded per fill, with zero fees in the default local deployment.

The tree insert/remove routines are linked as an external library to keep the book under EIP-170. `scripts/bookFactory.ts` deploys and links that library for local deployments/tests. The library accesses only the explicit tree storage passed to it and has no independent persistent state. Deploy a fresh registry and order book together for the version 10 market API.


To deploy against an existing registry and USDC on Anvil:

```sh
cp .env.sample .env
# Fill REGISTRY_ADDRESS and USDC_ADDRESS in .env.
yarn install
yarn test
yarn deploy --network localhost
# Save the printed proxy address as ORDERBOOK_ADDRESS.
# The script calls setOrderBook when the deployer owns the registry.
```

The deploy script sets both trade fees to zero, including the burn fee because USDC has no burn method. It uses the registry as the sole market registrar. The proxy owner is the deployment account and controls upgrades and token ID settings. If the deployer does not own the registry, its owner must call `setOrderBook` separately. Deploy a fresh proxy for this fork; its storage layout differs from upstream SWOB.

The original upstream documentation below describes the matching engine and historical deployment examples. Its Fantom asset addresses are not used by this fork's deploy script.

[![Continuous integration](https://github.com/PaintSwap/samwitch-orderbook/actions/workflows/main.yml/badge.svg)](https://github.com/PaintSwap/samwitch-orderbook/actions/workflows/main.yml)

![swob](https://github.com/PaintSwap/samwitch-orderbook/assets/84033732/977c060f-e6e7-418f-9d44-1012599f41c6)

![overall](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/doublesharp/8264fd8eb852ea096bf7ee56a7ab695a/raw/samwitch-orderbook-overall.json)
![statements](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/doublesharp/8264fd8eb852ea096bf7ee56a7ab695a/raw/samwitch-orderbook-statements.json)
![branches](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/doublesharp/8264fd8eb852ea096bf7ee56a7ab695a/raw/samwitch-orderbook-branches.json)
![functions](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/doublesharp/8264fd8eb852ea096bf7ee56a7ab695a/raw/samwitch-orderbook-functions.json)
![lines](https://img.shields.io/endpoint?url=https://gist.githubusercontent.com/doublesharp/8264fd8eb852ea096bf7ee56a7ab695a/raw/samwitch-orderbook-lines.json)

This efficient order book utilises the `BokkyPooBahsRedBlackTreeLibrary` library for sorting prices allowing `O(log n)` for tree segment insertion, traversal, and deletion. It supports batch orders and batch cancelling, `ERC2981` royalties, and a dev and burn fee on each trade.

It is kept gas efficient by packing data in many areas:

- Four orders (`uint24` quantity + `uint40` order id) into a 256bit word giving a 4x improvement compared to using 1 storage slot per order
- When taking from the order book no tokens/nfts are transferred. Instead the orderId is stored in a claimable array

The order book is kept healthy by requiring a minimum quantity that can be added - partial quantities can still be taken from the order book. Cancelling orders shifts all entries at that price level to remove gaps.

Constraints:

- The order quantity to be added to the book is limited to ~16mil
- The maximum number of orders in the book that can ever be added is limited to 1 trillion
- The maximum number of orders that can be added to a specific price level in its lifetime is 16 billion
- Cannot change tick for a tokenId after it's been set

While this order book was created for `ERC1155` NFTs it could be adapted for `ERC20` tokens.

Potential improvements:

- TokenInfo could use uint64 for both members and packed 2 in an array if tokenIds are sequential and limited
- Range delete of the red-black tree using split/join
- When cancelling an order some of the shifting logic can be improved to move some orders in segments in 1 go.

To start, copy `.env.sample` to `.env`. Set the registry and USDC addresses for deployment. Public networks also require a funded deployment key and a configured RPC.

```shell
yarn install

# To compile the contracts
yarn compile

# To run the tests
yarn test

# To get code coverage
yarn coverage

# To deploy the global order book proxy
yarn deploy --network <network>

# Export abi
yarn abi

# To fork or open a node connection
yarn fork
yarn fork --fork <rpc_url>

# To impersonate an account on a forked or local blockchain for debugging
yarn impersonate
```
