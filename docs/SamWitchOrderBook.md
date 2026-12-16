# SamWitchOrderBook

*Sam Witch (PaintSwap, Estfor Kingdom) &amp; 0xDoubleSharp*

> SamWitchOrderBook (SWOB)

This efficient ERC1155 order book is an upgradeable UUPS proxy contract. It has functions for bulk placing         limit orders, cancelling limit orders, and claiming NFTs and tokens from filled or partially filled orders.         It suppports ERC2981 royalties, and optional dev &amp; burn fees on successful trades.



## Methods

### UPGRADE_INTERFACE_VERSION

```solidity
function UPGRADE_INTERFACE_VERSION() external view returns (string)
```






#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | string | undefined |

### allOrdersAtPrice

```solidity
function allOrdersAtPrice(enum ISamWitchOrderBook.OrderSide side, address option, uint256 tokenId, uint72 price) external view returns (struct ISamWitchOrderBook.Order[])
```

Get all orders at a specific price level



#### Parameters

| Name | Type | Description |
|---|---|---|
| side | enum ISamWitchOrderBook.OrderSide | The side of the order book to get orders from |
| option | address | undefined |
| tokenId | uint256 | The token ID to get orders for |
| price | uint72 | The price level to get orders for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | ISamWitchOrderBook.Order[] | undefined |

### bookVersion

```solidity
function bookVersion() external pure returns (uint256)
```






#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | uint256 | undefined |

### cancelAndMakeLimitOrders

```solidity
function cancelAndMakeLimitOrders(uint256[] orderIds, ISamWitchOrderBook.CancelOrder[] orders, ISamWitchOrderBook.LimitOrder[] newOrders) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint256[] | undefined |
| orders | ISamWitchOrderBook.CancelOrder[] | undefined |
| newOrders | ISamWitchOrderBook.LimitOrder[] | undefined |

### cancelOrders

```solidity
function cancelOrders(uint256[] orderIds, ISamWitchOrderBook.CancelOrder[] orders) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint256[] | undefined |
| orders | ISamWitchOrderBook.CancelOrder[] | undefined |

### claimAll

```solidity
function claimAll(uint256[] coinOrderIds, uint256[] nftOrderIds) external nonpayable
```

Convience function to claim both tokens and nfts in filled or partially filled orders.         Must be the maker of these orders.



#### Parameters

| Name | Type | Description |
|---|---|---|
| coinOrderIds | uint256[] | Array of order IDs from which to claim tokens |
| nftOrderIds | uint256[] | Array of order IDs from which to claim NFTs |

### claimNFTs

```solidity
function claimNFTs(uint256[] orderIds) external nonpayable
```

Claim NFTs associated with filled or partially filled orders         Must be the maker of these orders.



#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint256[] | Array of order IDs from which to claim NFTs |

### claimTokens

```solidity
function claimTokens(uint256[] orderIds) external nonpayable
```

Claim tokens associated with filled or partially filled orders.         Must be the maker of these orders.



#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint256[] | Array of order IDs from which to claim NFTs |

### getClaimableTokenInfo

```solidity
function getClaimableTokenInfo(uint40 orderId) external view returns (struct ISamWitchOrderBook.ClaimableTokenInfo)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orderId | uint40 | undefined |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | ISamWitchOrderBook.ClaimableTokenInfo | undefined |

### getHighestBid

```solidity
function getHighestBid(address option, uint256 tokenId) external view returns (uint72)
```

Get the highest bid for a specific token ID



#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |
| tokenId | uint256 | The token ID to get the highest bid for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | uint72 | undefined |

### getLowestAsk

```solidity
function getLowestAsk(address option, uint256 tokenId) external view returns (uint72)
```

Get the lowest ask for a specific token ID



#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |
| tokenId | uint256 | The token ID to get the lowest ask for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | uint72 | undefined |

### getNode

```solidity
function getNode(enum ISamWitchOrderBook.OrderSide side, address option, uint256 tokenId, uint72 price) external view returns (struct BokkyPooBahsRedBlackTreeLibrary.Node)
```

Get the order book entry for a specific order ID



#### Parameters

| Name | Type | Description |
|---|---|---|
| side | enum ISamWitchOrderBook.OrderSide | The side of the order book to get the order from |
| option | address | undefined |
| tokenId | uint256 | The token ID to get the order for |
| price | uint72 | The price level to get the order for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | BokkyPooBahsRedBlackTreeLibrary.Node | undefined |

### getTokenIdInfo

```solidity
function getTokenIdInfo(address option, uint256 tokenId) external view returns (struct ISamWitchOrderBook.TokenIdInfo)
```

Get the token ID info for a specific token ID



#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |
| tokenId | uint256 | The token ID to get the info for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | ISamWitchOrderBook.TokenIdInfo | undefined |

### initialize

```solidity
function initialize(address registry_, address token, address devAddr, uint16 devFee, uint8 burntFee, uint16 maxOrdersPerPrice) external nonpayable
```

Initialize the contract as part of the proxy contract deployment



#### Parameters

| Name | Type | Description |
|---|---|---|
| registry_ | address | Address authorized to register newly created option markets |
| token | address | The quote token |
| devAddr | address | The address to receive trade fees |
| devFee | uint16 | The fee to send to the dev address (max 10%) |
| burntFee | uint8 | The fee to burn (max 2.55%) |
| maxOrdersPerPrice | uint16 | The maximum number of orders allowed at each price level |

### limitOrders

```solidity
function limitOrders(ISamWitchOrderBook.LimitOrder[] orders) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orders | ISamWitchOrderBook.LimitOrder[] | undefined |

### marketInfo

```solidity
function marketInfo(address option) external view returns (struct SamWitchOrderBook.MarketInfo)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | SamWitchOrderBook.MarketInfo | undefined |

### marketOrder

```solidity
function marketOrder(ISamWitchOrderBook.MarketOrder order) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| order | ISamWitchOrderBook.MarketOrder | undefined |

### nextOrderId

```solidity
function nextOrderId() external view returns (uint40)
```






#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | uint40 | undefined |

### nftsClaimable

```solidity
function nftsClaimable(uint40[] orderIds) external view returns (uint256[] amounts)
```

Get the amount of NFTs claimable for these orders



#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint40[] | The order IDs to get the claimable NFTs for |

#### Returns

| Name | Type | Description |
|---|---|---|
| amounts | uint256[] | undefined |

### nodeExists

```solidity
function nodeExists(enum ISamWitchOrderBook.OrderSide side, address option, uint256 tokenId, uint72 price) external view returns (bool)
```

Check if the node exists



#### Parameters

| Name | Type | Description |
|---|---|---|
| side | enum ISamWitchOrderBook.OrderSide | The side of the order book to get the order from |
| option | address | undefined |
| tokenId | uint256 | The token ID to get the order for |
| price | uint72 | The price level to get the order for |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | bool | undefined |

### onERC1155BatchReceived

```solidity
function onERC1155BatchReceived(address, address, uint256[], uint256[], bytes) external nonpayable returns (bytes4)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| _0 | address | undefined |
| _1 | address | undefined |
| _2 | uint256[] | undefined |
| _3 | uint256[] | undefined |
| _4 | bytes | undefined |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | bytes4 | undefined |

### onERC1155Received

```solidity
function onERC1155Received(address, address, uint256, uint256, bytes) external nonpayable returns (bytes4)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| _0 | address | undefined |
| _1 | address | undefined |
| _2 | uint256 | undefined |
| _3 | uint256 | undefined |
| _4 | bytes | undefined |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | bytes4 | undefined |

### owner

```solidity
function owner() external view returns (address)
```



*Returns the address of the current owner.*


#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | address | undefined |

### proxiableUUID

```solidity
function proxiableUUID() external view returns (bytes32)
```



*Implementation of the ERC-1822 {proxiableUUID} function. This returns the storage slot used by the implementation. It is used to validate the implementation&#39;s compatibility when performing an upgrade. IMPORTANT: A proxy pointing at a proxiable contract should not be considered proxiable itself, because this risks bricking a proxy that upgrades to it, by delegating to itself until out of gas. Thus it is critical that this function revert if invoked through a proxy. This is guaranteed by the `notDelegated` modifier.*


#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | bytes32 | undefined |

### quoteToken

```solidity
function quoteToken() external view returns (address)
```






#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | address | undefined |

### registerMarket

```solidity
function registerMarket(address option, uint64 tradingEnd) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |
| tradingEnd | uint64 | undefined |

### registerOffer

```solidity
function registerOffer(uint256 tokenId) external nonpayable
```

A registered market announces an immutable offer created during minting.



#### Parameters

| Name | Type | Description |
|---|---|---|
| tokenId | uint256 | undefined |

### registry

```solidity
function registry() external view returns (address)
```






#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | address | undefined |

### renounceOwnership

```solidity
function renounceOwnership() external nonpayable
```



*Leaves the contract without owner. It will not be possible to call `onlyOwner` functions. Can only be called by the current owner. NOTE: Renouncing ownership will leave the contract without an owner, thereby disabling any functionality that is only available to the owner.*


### setFees

```solidity
function setFees(address devAddr, uint16 devFee, uint8 burntFee) external nonpayable
```

Set the fees for the contract



#### Parameters

| Name | Type | Description |
|---|---|---|
| devAddr | address | The address to receive trade fees |
| devFee | uint16 | The fee to send to the dev address (max 10%) |
| burntFee | uint8 | The fee to burn (max 2%) |

### setMaxOrdersPerPrice

```solidity
function setMaxOrdersPerPrice(uint16 maxOrdersPerPrice) external nonpayable
```

Set the maximum amount of orders allowed at a specific price level



#### Parameters

| Name | Type | Description |
|---|---|---|
| maxOrdersPerPrice | uint16 | The new maximum amount of orders allowed at a specific price level |

### setTokenIdInfos

```solidity
function setTokenIdInfos(address option, uint256[] tokenIds, ISamWitchOrderBook.TokenIdInfo[] tokenIdInfos) external nonpayable
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |
| tokenIds | uint256[] | undefined |
| tokenIdInfos | ISamWitchOrderBook.TokenIdInfo[] | undefined |

### supportsInterface

```solidity
function supportsInterface(bytes4 interfaceId) external view returns (bool)
```



*See {IERC165-supportsInterface}.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| interfaceId | bytes4 | undefined |

#### Returns

| Name | Type | Description |
|---|---|---|
| _0 | bool | undefined |

### tokensClaimable

```solidity
function tokensClaimable(uint40[] orderIds) external view returns (uint256 amount)
```

Get the amount of tokens claimable for these orders



#### Parameters

| Name | Type | Description |
|---|---|---|
| orderIds | uint40[] | The order IDs of which to find the claimable tokens for |

#### Returns

| Name | Type | Description |
|---|---|---|
| amount | uint256 | undefined |

### transferOwnership

```solidity
function transferOwnership(address newOwner) external nonpayable
```



*Transfers ownership of the contract to a new account (`newOwner`). Can only be called by the current owner.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| newOwner | address | undefined |

### updateRoyaltyFee

```solidity
function updateRoyaltyFee(address option) external nonpayable
```

Updates royalty terms for one market. Assumes its token IDs share royalty terms.



#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |

### upgradeToAndCall

```solidity
function upgradeToAndCall(address newImplementation, bytes data) external payable
```



*Upgrade the implementation of the proxy to `newImplementation`, and subsequently execute the function call encoded in `data`. Calls {_authorizeUpgrade}. Emits an {Upgraded} event.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| newImplementation | address | undefined |
| data | bytes | undefined |



## Events

### AddedToBook

```solidity
event AddedToBook(address maker, enum ISamWitchOrderBook.OrderSide side, uint256 orderId, address option, uint256 tokenId, uint256 price, uint256 quantity)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| maker  | address | undefined |
| side  | enum ISamWitchOrderBook.OrderSide | undefined |
| orderId  | uint256 | undefined |
| option  | address | undefined |
| tokenId  | uint256 | undefined |
| price  | uint256 | undefined |
| quantity  | uint256 | undefined |

### ClaimedNFTs

```solidity
event ClaimedNFTs(address user, uint256[] orderIds, address[] options, uint256[] tokenIds, uint256[] amounts)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| user  | address | undefined |
| orderIds  | uint256[] | undefined |
| options  | address[] | undefined |
| tokenIds  | uint256[] | undefined |
| amounts  | uint256[] | undefined |

### ClaimedTokens

```solidity
event ClaimedTokens(address user, uint256[] orderIds, uint256 amount)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| user  | address | undefined |
| orderIds  | uint256[] | undefined |
| amount  | uint256 | undefined |

### FailedToAddToBook

```solidity
event FailedToAddToBook(address maker, enum ISamWitchOrderBook.OrderSide side, address option, uint256 tokenId, uint256 price, uint256 quantity)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| maker  | address | undefined |
| side  | enum ISamWitchOrderBook.OrderSide | undefined |
| option  | address | undefined |
| tokenId  | uint256 | undefined |
| price  | uint256 | undefined |
| quantity  | uint256 | undefined |

### Initialized

```solidity
event Initialized(uint64 version)
```



*Triggered when the contract has been initialized or reinitialized.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| version  | uint64 | undefined |

### MarketRegistered

```solidity
event MarketRegistered(address indexed option, uint64 expiry, uint64 tradingEnd)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option `indexed` | address | undefined |
| expiry  | uint64 | undefined |
| tradingEnd  | uint64 | undefined |

### OrdersCancelled

```solidity
event OrdersCancelled(address maker, uint256[] orderIds)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| maker  | address | undefined |
| orderIds  | uint256[] | undefined |

### OrdersMatched

```solidity
event OrdersMatched(address taker, uint256[] orderIds, uint256[] quantities)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| taker  | address | undefined |
| orderIds  | uint256[] | undefined |
| quantities  | uint256[] | undefined |

### OwnershipTransferred

```solidity
event OwnershipTransferred(address indexed previousOwner, address indexed newOwner)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| previousOwner `indexed` | address | undefined |
| newOwner `indexed` | address | undefined |

### SetFees

```solidity
event SetFees(address devAddr, uint256 devFee, uint256 burntFee)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| devAddr  | address | undefined |
| devFee  | uint256 | undefined |
| burntFee  | uint256 | undefined |

### SetMaxOrdersPerPriceLevel

```solidity
event SetMaxOrdersPerPriceLevel(uint256 maxOrdesrsPerPrice)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| maxOrdesrsPerPrice  | uint256 | undefined |

### SetTokenIdInfos

```solidity
event SetTokenIdInfos(address option, uint256[] tokenIds, ISamWitchOrderBook.TokenIdInfo[] tokenInfos)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option  | address | undefined |
| tokenIds  | uint256[] | undefined |
| tokenInfos  | ISamWitchOrderBook.TokenIdInfo[] | undefined |

### Upgraded

```solidity
event Upgraded(address indexed implementation)
```



*Emitted when the implementation is upgraded.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| implementation `indexed` | address | undefined |



## Errors

### AddressEmptyCode

```solidity
error AddressEmptyCode(address target)
```



*There&#39;s no code at `target` (it is not a contract).*

#### Parameters

| Name | Type | Description |
|---|---|---|
| target | address | undefined |

### ClaimingTooManyOrders

```solidity
error ClaimingTooManyOrders()
```






### DevFeeNotSet

```solidity
error DevFeeNotSet()
```






### DevFeeTooHigh

```solidity
error DevFeeTooHigh()
```






### ERC1967InvalidImplementation

```solidity
error ERC1967InvalidImplementation(address implementation)
```



*The `implementation` of the proxy is invalid.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| implementation | address | undefined |

### ERC1967NonPayable

```solidity
error ERC1967NonPayable()
```



*An upgrade function sees `msg.value &gt; 0` that may be lost.*


### FailedCall

```solidity
error FailedCall()
```



*A call to an address target failed. The target may have reverted.*


### FailedToTakeFromBook

```solidity
error FailedToTakeFromBook(address taker, enum ISamWitchOrderBook.OrderSide side, uint256 tokenId, uint256 quantityRemaining)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| taker | address | undefined |
| side | enum ISamWitchOrderBook.OrderSide | undefined |
| tokenId | uint256 | undefined |
| quantityRemaining | uint256 | undefined |

### InvalidInitialization

```solidity
error InvalidInitialization()
```



*The contract is already initialized.*


### InvalidMarket

```solidity
error InvalidMarket()
```






### InvalidTokenId

```solidity
error InvalidTokenId(uint256 tokenId)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| tokenId | uint256 | undefined |

### KeyCannotBeZero

```solidity
error KeyCannotBeZero()
```






### KeyDoesntExist

```solidity
error KeyDoesntExist()
```






### LengthMismatch

```solidity
error LengthMismatch()
```






### MaxOrdersNotMultipleOfOrdersInSegment

```solidity
error MaxOrdersNotMultipleOfOrdersInSegment()
```






### NoQuantity

```solidity
error NoQuantity()
```






### NotERC1155

```solidity
error NotERC1155()
```






### NotInitializing

```solidity
error NotInitializing()
```



*The contract is not initializing.*


### NotMaker

```solidity
error NotMaker()
```






### NotRegistry

```solidity
error NotRegistry()
```






### NothingToClaim

```solidity
error NothingToClaim()
```






### OrderNotFound

```solidity
error OrderNotFound(uint256 orderId, uint256 price)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orderId | uint256 | undefined |
| price | uint256 | undefined |

### OrderNotFoundInTree

```solidity
error OrderNotFoundInTree(uint256 orderId, uint256 price)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| orderId | uint256 | undefined |
| price | uint256 | undefined |

### OwnableInvalidOwner

```solidity
error OwnableInvalidOwner(address owner)
```



*The owner is not a valid owner account. (eg. `address(0)`)*

#### Parameters

| Name | Type | Description |
|---|---|---|
| owner | address | undefined |

### OwnableUnauthorizedAccount

```solidity
error OwnableUnauthorizedAccount(address account)
```



*The caller account is not authorized to perform an operation.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| account | address | undefined |

### PriceNotMultipleOfTick

```solidity
error PriceNotMultipleOfTick(uint256 tick)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| tick | uint256 | undefined |

### PriceZero

```solidity
error PriceZero()
```






### PrimarySaleToSeller

```solidity
error PrimarySaleToSeller()
```






### ReentrancyGuardReentrantCall

```solidity
error ReentrancyGuardReentrantCall()
```



*Unauthorized reentrant call.*


### SafeCastOverflowedUintDowncast

```solidity
error SafeCastOverflowedUintDowncast(uint8 bits, uint256 value)
```



*Value doesn&#39;t fit in an uint of `bits` size.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| bits | uint8 | undefined |
| value | uint256 | undefined |

### SafeERC20FailedOperation

```solidity
error SafeERC20FailedOperation(address token)
```



*An operation with an ERC-20 token failed.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| token | address | undefined |

### TickCannotBeChanged

```solidity
error TickCannotBeChanged()
```






### TokenDoesntExist

```solidity
error TokenDoesntExist(uint256 tokenId)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| tokenId | uint256 | undefined |

### TooManyOrdersHit

```solidity
error TooManyOrdersHit()
```






### TotalCostConditionNotMet

```solidity
error TotalCostConditionNotMet()
```






### TradingClosed

```solidity
error TradingClosed(address option)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |

### UUPSUnauthorizedCallContext

```solidity
error UUPSUnauthorizedCallContext()
```



*The call is from an unauthorized context.*


### UUPSUnsupportedProxiableUUID

```solidity
error UUPSUnsupportedProxiableUUID(bytes32 slot)
```



*The storage `slot` is unsupported as a UUID.*

#### Parameters

| Name | Type | Description |
|---|---|---|
| slot | bytes32 | undefined |

### UnregisteredMarket

```solidity
error UnregisteredMarket(address option)
```





#### Parameters

| Name | Type | Description |
|---|---|---|
| option | address | undefined |

### WrongClaimType

```solidity
error WrongClaimType()
```






### ZeroAddress

```solidity
error ZeroAddress()
```







