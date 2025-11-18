;; Decentralized Multi-Type Auction Marketplace
;; A comprehensive platform for conducting English, Dutch, and sealed-bid auctions with automated bidding, platform fee management, and user statistics tracking

(define-constant contract-owner tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-AUCTION-ENDED (err u104))
(define-constant ERR-AUCTION-NOT-ENDED (err u105))
(define-constant ERR-INSUFFICIENT-BID (err u106))
(define-constant ERR-ALREADY-CLAIMED (err u107))
(define-constant ERR-NO-BIDS (err u108))
(define-constant ERR-INVALID-DURATION (err u109))
(define-constant ERR-AUCTION-ACTIVE (err u110))
(define-constant ERR-SELF-BID (err u111))
(define-constant ERR-RESERVE-NOT-MET (err u112))
(define-constant ERR-INVALID-PARAMS (err u113))
(define-constant ERR-INVALID-INPUT (err u114))

(define-constant platform-fee-basis-points u250)
(define-constant fee-denominator u10000)
(define-constant min-auction-duration u6)
(define-constant max-auction-duration u4320)

(define-data-var next-auction-id uint u0)
(define-data-var platform-fee-enabled bool true)

(define-map auction-listings
  { auction-id: uint }
  {
    seller: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    starting-price: uint,
    reserve-price: (optional uint),
    current-bid: uint,
    highest-bidder: (optional principal),
    end-block: uint,
    ended: bool,
    claimed: bool,
    auction-type: (string-ascii 20),
    category: (string-ascii 50),
    image-url: (optional (string-ascii 200))
  }
)

(define-map bidder-records
  { auction-id: uint, bidder: principal }
  { amount: uint, block-height: uint, timestamp: uint }
)

(define-map auction-bid-history
  { auction-id: uint }
  { bid-count: uint, total-volume: uint }
)

(define-map participant-statistics
  { user: principal }
  { auctions-created: uint, bids-placed: uint, auctions-won: uint }
)

(define-map pending-refunds
  { auction-id: uint, bidder: principal }
  { amount: uint, claimed: bool }
)

(define-map time-extensions
  { auction-id: uint }
  { extensions-used: uint, last-extension-block: uint }
)

(define-map authorized-admins principal bool)

(define-private (validate-string-input (input (string-ascii 500)))
  (and (> (len input) u0) (<= (len input) u500))
)

(define-private (validate-auction-type-input (auction-type (string-ascii 20)))
  (or 
    (is-eq auction-type "english") 
    (is-eq auction-type "dutch") 
    (is-eq auction-type "sealed-bid")
  )
)

(define-private (validate-category-input (category (string-ascii 50)))
  (and (> (len category) u0) (<= (len category) u50))
)

(define-private (validate-image-url-input (url (optional (string-ascii 200))))
  (match url
    some-url (and (> (len some-url) u0) (<= (len some-url) u200))
    true
  )
)

(define-private (validate-reserve-price-logic (reserve (optional uint)) (starting-price uint))
  (match reserve
    some-reserve 
      (if (>= some-reserve starting-price)
        (some some-reserve)
        none)
    none
  )
)

(define-private (fetch-auction-data (auction-id uint))
  (map-get? auction-listings { auction-id: auction-id })
)

(define-private (validate-principal-input (user principal))
  (and
    (not (is-eq user (as-contract tx-sender)))
    (not (is-eq user 'SP000000000000000000002Q6VF78))
  )
)

(define-read-only (get-auction-details (auction-id uint))
  (fetch-auction-data auction-id)
)

(define-read-only (get-total-auctions)
  (var-get next-auction-id)
)

(define-read-only (get-bidder-info (auction-id uint) (bidder principal))
  (if (validate-principal-input bidder)
    (map-get? bidder-records { auction-id: auction-id, bidder: bidder })
    none
  )
)

(define-read-only (get-auction-bid-stats (auction-id uint))
  (map-get? auction-bid-history { auction-id: auction-id })
)

(define-read-only (get-participant-stats (user principal))
  (if (validate-principal-input user)
    (map-get? participant-statistics { user: user })
    none
  )
)

(define-read-only (check-auction-ended (auction-id uint))
  (match (fetch-auction-data auction-id)
    auction (>= stacks-block-height (get end-block auction))
    false
  )
)

(define-read-only (calculate-remaining-time (auction-id uint))
  (match (fetch-auction-data auction-id)
    auction 
      (if (>= stacks-block-height (get end-block auction))
        u0
        (- (get end-block auction) stacks-block-height)
      )
    u0
  )
)

(define-read-only (check-admin-status (user principal))
  (if (validate-principal-input user)
    (default-to false (map-get? authorized-admins user))
    false
  )
)

(define-read-only (get-fee-status)
  (var-get platform-fee-enabled)
)

(define-read-only (compute-platform-fee (amount uint))
  (if (var-get platform-fee-enabled)
    (/ (* amount platform-fee-basis-points) fee-denominator)
    u0
  )
)

(define-read-only (get-pending-refund (auction-id uint) (bidder principal))
  (if (validate-principal-input bidder)
    (map-get? pending-refunds { auction-id: auction-id, bidder: bidder })
    none
  )
)

(define-private (increment-auctions-created (user principal))
  (let (
    (current-stats (default-to 
      { auctions-created: u0, bids-placed: u0, auctions-won: u0 }
      (map-get? participant-statistics { user: user })
    ))
  )
    (map-set participant-statistics
      { user: user }
      (merge current-stats { auctions-created: (+ (get auctions-created current-stats) u1) })
    )
  )
)

(define-private (increment-bids-placed (user principal))
  (let (
    (current-stats (default-to 
      { auctions-created: u0, bids-placed: u0, auctions-won: u0 }
      (map-get? participant-statistics { user: user })
    ))
  )
    (map-set participant-statistics
      { user: user }
      (merge current-stats { bids-placed: (+ (get bids-placed current-stats) u1) })
    )
  )
)

(define-private (increment-auctions-won (user principal))
  (let (
    (current-stats (default-to 
      { auctions-created: u0, bids-placed: u0, auctions-won: u0 }
      (map-get? participant-statistics { user: user })
    ))
  )
    (map-set participant-statistics
      { user: user }
      (merge current-stats { auctions-won: (+ (get auctions-won current-stats) u1) })
    )
  )
)

(define-public (create-new-auction 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (starting-price uint)
  (reserve-price (optional uint))
  (duration uint)
  (auction-type (string-ascii 20))
  (category (string-ascii 50))
  (image-url (optional (string-ascii 200)))
)
  (let (
    (new-id (+ (var-get next-auction-id) u1))
    (closing-block (+ stacks-block-height duration))
  )
    (asserts! (validate-string-input title) ERR-INVALID-INPUT)
    (asserts! (validate-string-input description) ERR-INVALID-INPUT)
    (asserts! (validate-category-input category) ERR-INVALID-INPUT)
    (asserts! (validate-auction-type-input auction-type) ERR-INVALID-INPUT)
    (asserts! (validate-image-url-input image-url) ERR-INVALID-INPUT)
    (asserts! (> starting-price u0) ERR-INVALID-AMOUNT)
    (asserts! (and (>= duration min-auction-duration) (<= duration max-auction-duration)) ERR-INVALID-DURATION)
    
    (let (
      (validated-reserve (validate-reserve-price-logic reserve-price starting-price))
    )
      (match reserve-price
        some-reserve (asserts! (is-some validated-reserve) ERR-INVALID-PARAMS)
        true
      )
      
      (map-set auction-listings
        { auction-id: new-id }
        {
          seller: tx-sender,
          title: title,
          description: description,
          starting-price: starting-price,
          reserve-price: validated-reserve,
          current-bid: starting-price,
          highest-bidder: none,
          end-block: closing-block,
          ended: false,
          claimed: false,
          auction-type: auction-type,
          category: category,
          image-url: image-url
        }
      )
    )
    
    (map-set auction-bid-history
      { auction-id: new-id }
      { bid-count: u0, total-volume: u0 }
    )
    
    (increment-auctions-created tx-sender)
    (var-set next-auction-id new-id)
    
    (print {
      event: "auction-created",
      auction-id: new-id,
      seller: tx-sender,
      title: title,
      starting-price: starting-price,
      end-block: closing-block
    })
    
    (ok new-id)
  )
)

(define-public (submit-bid (auction-id uint) (bid-amount uint))
  (begin
    (asserts! (> auction-id u0) ERR-INVALID-INPUT)
    (asserts! (> bid-amount u0) ERR-INVALID-AMOUNT)
    
    (let (
      (auction-data (unwrap! (fetch-auction-data auction-id) ERR-NOT-FOUND))
      (current-block stacks-block-height)
    )
      (asserts! (not (is-eq tx-sender (get seller auction-data))) ERR-SELF-BID)
      (asserts! (< current-block (get end-block auction-data)) ERR-AUCTION-ENDED)
      (asserts! (> bid-amount (get current-bid auction-data)) ERR-INSUFFICIENT-BID)
      (asserts! (not (get ended auction-data)) ERR-AUCTION-ENDED)
      
      (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
      
      (match (get highest-bidder auction-data)
        previous-bidder 
          (begin
            (try! (as-contract (stx-transfer? (get current-bid auction-data) tx-sender previous-bidder)))
            (map-set pending-refunds
              { auction-id: auction-id, bidder: previous-bidder }
              { amount: (get current-bid auction-data), claimed: true }
            )
          )
        true
      )
      
      (map-set auction-listings
        { auction-id: auction-id }
        (merge auction-data {
          current-bid: bid-amount,
          highest-bidder: (some tx-sender)
        })
      )
      
      (map-set bidder-records
        { auction-id: auction-id, bidder: tx-sender }
        { 
          amount: bid-amount, 
          block-height: current-block,
          timestamp: (unwrap-panic (get-stacks-block-info? time current-block))
        }
      )
      
      (let (
        (bid-stats (default-to { bid-count: u0, total-volume: u0 } 
                             (map-get? auction-bid-history { auction-id: auction-id })))
      )
        (map-set auction-bid-history
          { auction-id: auction-id }
          {
            bid-count: (+ (get bid-count bid-stats) u1),
            total-volume: (+ (get total-volume bid-stats) bid-amount)
          }
        )
      )
      
      (increment-bids-placed tx-sender)
      
      (let (
        (blocks-remaining (- (get end-block auction-data) current-block))
        (extension-data (default-to { extensions-used: u0, last-extension-block: u0 } 
                                    (map-get? time-extensions { auction-id: auction-id })))
      )
        (if (and (<= blocks-remaining u10) (< (get extensions-used extension-data) u3))
          (begin
            (map-set auction-listings
              { auction-id: auction-id }
              (merge (unwrap-panic (map-get? auction-listings { auction-id: auction-id })) {
                end-block: (+ (get end-block auction-data) u10)
              })
            )
            (map-set time-extensions
              { auction-id: auction-id }
              {
                extensions-used: (+ (get extensions-used extension-data) u1),
                last-extension-block: current-block
              }
            )
          )
          true
        )
      )
      
      (print {
        event: "bid-placed",
        auction-id: auction-id,
        bidder: tx-sender,
        amount: bid-amount,
        block-height: current-block
      })
      
      (ok true)
    )
  )
)

(define-public (finalize-auction (auction-id uint))
  (begin
    (asserts! (> auction-id u0) ERR-INVALID-INPUT)
    
    (let (
      (auction-data (unwrap! (fetch-auction-data auction-id) ERR-NOT-FOUND))
    )
      (asserts! (>= stacks-block-height (get end-block auction-data)) ERR-AUCTION-NOT-ENDED)
      (asserts! (not (get ended auction-data)) ERR-AUCTION-ENDED)
      
      (map-set auction-listings
        { auction-id: auction-id }
        (merge auction-data { ended: true })
      )
      
      (print {
        event: "auction-ended",
        auction-id: auction-id,
        winner: (get highest-bidder auction-data),
        final-bid: (get current-bid auction-data)
      })
      
      (ok true)
    )
  )
)

(define-public (claim-auction-settlement (auction-id uint))
  (begin
    (asserts! (> auction-id u0) ERR-INVALID-INPUT)
    
    (let (
      (auction-data (unwrap! (fetch-auction-data auction-id) ERR-NOT-FOUND))
      (caller-is-seller (is-eq tx-sender (get seller auction-data)))
      (caller-is-winner (match (get highest-bidder auction-data)
                    winner (is-eq tx-sender winner)
                    false))
    )
      (asserts! (get ended auction-data) ERR-AUCTION-NOT-ENDED)
      (asserts! (not (get claimed auction-data)) ERR-ALREADY-CLAIMED)
      (asserts! (or caller-is-seller caller-is-winner) ERR-UNAUTHORIZED-ACCESS)
      
      (match (get reserve-price auction-data)
        reserve-amount (asserts! (>= (get current-bid auction-data) reserve-amount) ERR-RESERVE-NOT-MET)
        true
      )
      
      (if caller-is-seller
        (begin
          (asserts! (is-some (get highest-bidder auction-data)) ERR-NO-BIDS)
          (let (
            (winning-bid (get current-bid auction-data))
            (platform-fee-amount (if (var-get platform-fee-enabled)
                            (/ (* winning-bid platform-fee-basis-points) fee-denominator)
                            u0))
            (seller-payment (- winning-bid platform-fee-amount))
          )
            (try! (as-contract (stx-transfer? seller-payment tx-sender (get seller auction-data))))
            
            (if (> platform-fee-amount u0)
              (try! (as-contract (stx-transfer? platform-fee-amount tx-sender contract-owner)))
              true
            )
            
            (match (get highest-bidder auction-data)
              winner (increment-auctions-won winner)
              true
            )
          )
        )
        true
      )
      
      (map-set auction-listings
        { auction-id: auction-id }
        (merge auction-data { claimed: true })
      )
      
      (print {
        event: "auction-claimed",
        auction-id: auction-id,
        claimer: tx-sender,
        amount: (get current-bid auction-data)
      })
      
      (ok true)
    )
  )
)

(define-public (cancel-auction-listing (auction-id uint))
  (begin
    (asserts! (> auction-id u0) ERR-INVALID-INPUT)
    
    (let (
      (auction-data (unwrap! (fetch-auction-data auction-id) ERR-NOT-FOUND))
    )
      (asserts! (is-eq tx-sender (get seller auction-data)) ERR-UNAUTHORIZED-ACCESS)
      (asserts! (is-none (get highest-bidder auction-data)) ERR-AUCTION-ACTIVE)
      (asserts! (not (get ended auction-data)) ERR-AUCTION-ENDED)
      
      (map-set auction-listings
        { auction-id: auction-id }
        (merge auction-data { ended: true, claimed: true })
      )
      
      (print {
        event: "auction-cancelled",
        auction-id: auction-id,
        seller: tx-sender
      })
      
      (ok true)
    )
  )
)

(define-public (grant-admin-access (new-admin principal))
  (begin
    (asserts! (validate-principal-input new-admin) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (map-set authorized-admins new-admin true)
    (ok true)
  )
)

(define-public (revoke-admin-access (admin principal))
  (begin
    (asserts! (validate-principal-input admin) ERR-INVALID-INPUT)
    (asserts! (is-eq tx-sender contract-owner) ERR-OWNER-ONLY)
    (map-delete authorized-admins admin)
    (ok true)
  )
)

(define-public (toggle-fee-collection)
  (let (
    (caller-is-owner (is-eq tx-sender contract-owner))
    (caller-is-admin (default-to false (map-get? authorized-admins tx-sender)))
  )
    (asserts! (or caller-is-owner caller-is-admin) ERR-UNAUTHORIZED-ACCESS)
    (var-set platform-fee-enabled (not (var-get platform-fee-enabled)))
    (ok (var-get platform-fee-enabled))
  )
)

(define-private (initialize-contract)
  (map-set authorized-admins contract-owner true)
)

(initialize-contract)