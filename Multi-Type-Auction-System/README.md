# Decentralized Multi-Type Auction Marketplace

## Overview

A comprehensive Clarity smart contract for the Stacks blockchain that enables decentralized auction functionality with support for multiple auction types (English, Dutch, and sealed-bid). The platform includes automated bidding, platform fee management, time extensions, user statistics tracking, and secure fund settlement.

## Contract Information

**Contract Name:** Decentralized Multi-Type Auction Marketplace  
**Blockchain:** Stacks (Clarity Smart Contract)  
**Version:** 1.0  
**License:** Open Source

## Key Features

### Core Auction Functionality
- Multiple auction types: English, Dutch, and Sealed-bid auctions
- Configurable starting prices and reserve prices
- Automated bid validation and processing
- Automatic refunds for outbid participants
- Time-based auction expiration with block height tracking
- Auction cancellation for sellers (before first bid)

### Advanced Features
- Automatic auction extension when bids placed in final 10 blocks (up to 3 extensions)
- Platform fee system (2.5% default, toggleable by admins)
- Comprehensive bid history and statistics tracking
- User performance metrics (auctions created, bids placed, auctions won)
- Admin access control system
- Refund tracking and transparency

### Security Features
- Input validation for all user-provided data
- Principal validation to prevent contract and zero address interactions
- Reserve price validation and enforcement
- Self-bidding prevention
- Authorization checks on sensitive operations
- Auction state management to prevent double-claiming

## Contract Architecture

### Constants

**Error Constants:**
- ERR-OWNER-ONLY (u100): Operation restricted to contract owner
- ERR-NOT-FOUND (u101): Auction does not exist
- ERR-UNAUTHORIZED-ACCESS (u102): Caller lacks required permissions
- ERR-INVALID-AMOUNT (u103): Invalid monetary amount provided
- ERR-AUCTION-ENDED (u104): Auction has already ended
- ERR-AUCTION-NOT-ENDED (u105): Auction has not yet ended
- ERR-INSUFFICIENT-BID (u106): Bid amount too low
- ERR-ALREADY-CLAIMED (u107): Auction proceeds already claimed
- ERR-NO-BIDS (u108): No bids placed on auction
- ERR-INVALID-DURATION (u109): Invalid auction duration
- ERR-AUCTION-ACTIVE (u110): Auction has active bids
- ERR-SELF-BID (u111): Seller cannot bid on own auction
- ERR-RESERVE-NOT-MET (u112): Reserve price not met
- ERR-INVALID-PARAMS (u113): Invalid parameters provided
- ERR-INVALID-INPUT (u114): Invalid input data

**Configuration Constants:**
- platform-fee-basis-points: 250 (2.5%)
- fee-denominator: 10000
- min-auction-duration: 6 blocks (approximately 1 hour)
- max-auction-duration: 4320 blocks (approximately 30 days)

### Data Structures

**auction-listings:**
Stores complete auction information including seller, pricing, timing, and status.

**bidder-records:**
Tracks individual bid details with timestamp and block height.

**auction-bid-history:**
Aggregates bid count and total volume per auction.

**participant-statistics:**
Maintains user-level metrics for auctions created, bids placed, and auctions won.

**pending-refunds:**
Records refund transactions for transparency.

**time-extensions:**
Tracks auction time extensions to prevent abuse.

**authorized-admins:**
Manages administrative access control.

### Data Variables

- next-auction-id: Counter for generating unique auction IDs
- platform-fee-enabled: Toggle for platform fee collection

## Public Functions

### create-new-auction
Creates a new auction listing with full validation.

**Parameters:**
- title (string-ascii 100): Auction title
- description (string-ascii 500): Detailed description
- starting-price (uint): Minimum bid amount in microSTX
- reserve-price (optional uint): Minimum acceptable final price
- duration (uint): Auction length in blocks
- auction-type (string-ascii 20): "english", "dutch", or "sealed-bid"
- category (string-ascii 50): Auction category
- image-url (optional string-ascii 200): Item image URL

**Returns:** (ok auction-id) on success

**Validations:**
- All string inputs must be non-empty and within length limits
- Starting price must be greater than zero
- Duration must be between min-auction-duration and max-auction-duration
- Reserve price must be >= starting price if provided
- Auction type must be valid
- Image URL must be valid format if provided

### submit-bid
Places a bid on an active auction.

**Parameters:**
- auction-id (uint): Target auction identifier
- bid-amount (uint): Bid amount in microSTX

**Returns:** (ok true) on success

**Process:**
1. Validates auction exists and is active
2. Confirms bid exceeds current highest bid
3. Transfers STX from bidder to contract
4. Refunds previous highest bidder
5. Updates auction state with new highest bid
6. Records bid in history
7. Checks for time extension eligibility

**Validations:**
- Auction must exist and not be ended
- Caller cannot be seller
- Bid must exceed current highest bid
- Auction end block must not be reached

### finalize-auction
Marks an auction as ended after expiration.

**Parameters:**
- auction-id (uint): Auction to finalize

**Returns:** (ok true) on success

**Requirements:**
- Current block height must be >= auction end block
- Auction must not already be marked as ended

### claim-auction-settlement
Allows seller or winner to claim auction results.

**Parameters:**
- auction-id (uint): Auction to settle

**Returns:** (ok true) on success

**Seller Claims:**
- Validates reserve price was met (if set)
- Calculates and deducts platform fee
- Transfers net proceeds to seller
- Transfers platform fee to contract owner
- Updates winner statistics

**Winner Claims:**
- Placeholder for NFT/item transfer logic
- Validates winner status

**Requirements:**
- Auction must be ended
- Auction must not be already claimed
- Caller must be seller or winner
- Reserve price must be met (if applicable)

### cancel-auction-listing
Cancels an auction before any bids are placed.

**Parameters:**
- auction-id (uint): Auction to cancel

**Returns:** (ok true) on success

**Requirements:**
- Caller must be auction seller
- No bids must have been placed
- Auction must not be ended

### grant-admin-access
Adds a new contract administrator (owner only).

**Parameters:**
- new-admin (principal): Address to grant admin rights

**Returns:** (ok true) on success

### revoke-admin-access
Removes administrator privileges (owner only).

**Parameters:**
- admin (principal): Address to revoke admin rights

**Returns:** (ok true) on success

### toggle-fee-collection
Enables or disables platform fee collection (admin only).

**Parameters:** None

**Returns:** (ok bool) with new fee status

## Read-Only Functions

### get-auction-details
Retrieves complete auction information.

**Parameters:**
- auction-id (uint)

**Returns:** (optional auction-data)

### get-total-auctions
Returns the total number of auctions created.

**Returns:** uint

### get-bidder-info
Fetches specific bid details for a bidder.

**Parameters:**
- auction-id (uint)
- bidder (principal)

**Returns:** (optional bid-record)

### get-auction-bid-stats
Returns aggregated bid statistics for an auction.

**Parameters:**
- auction-id (uint)

**Returns:** (optional { bid-count: uint, total-volume: uint })

### get-participant-stats
Retrieves user performance metrics.

**Parameters:**
- user (principal)

**Returns:** (optional { auctions-created: uint, bids-placed: uint, auctions-won: uint })

### check-auction-ended
Determines if an auction has expired.

**Parameters:**
- auction-id (uint)

**Returns:** bool

### calculate-remaining-time
Calculates blocks remaining until auction end.

**Parameters:**
- auction-id (uint)

**Returns:** uint (blocks remaining, 0 if ended)

### check-admin-status
Verifies if address has admin privileges.

**Parameters:**
- user (principal)

**Returns:** bool

### get-fee-status
Returns current platform fee enabled status.

**Returns:** bool

### compute-platform-fee
Calculates platform fee for a given amount.

**Parameters:**
- amount (uint)

**Returns:** uint (fee in microSTX)

### get-pending-refund
Retrieves refund information for a bidder.

**Parameters:**
- auction-id (uint)
- bidder (principal)

**Returns:** (optional { amount: uint, claimed: bool })

## Private Functions

### validate-string-input
Ensures string inputs are non-empty and within bounds.

### validate-auction-type-input
Confirms auction type is one of the supported types.

### validate-category-input
Validates category string format and length.

### validate-image-url-input
Checks image URL format and length.

### validate-reserve-price-logic
Ensures reserve price is logical relative to starting price.

### fetch-auction-data
Internal helper to retrieve auction data from storage.

### validate-principal-input
Prevents interaction with contract or zero addresses.

### increment-auctions-created
Updates user statistics for auction creation.

### increment-bids-placed
Updates user statistics for bid placement.

### increment-auctions-won
Updates user statistics for auction wins.

### initialize-contract
Sets up contract owner as initial admin (called on deployment).