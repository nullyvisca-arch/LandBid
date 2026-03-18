;; Digital Land Auction Smart Contract
;; Transparent government land allocation system with bidding functionality
;; Ensures fair, transparent, and immutable land auctions on Stacks blockchain

;; ============================================================================
;; CONSTANTS AND ERROR CODES
;; ============================================================================

;; Error codes for various failure conditions
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LAND-NOT-FOUND (err u101))
(define-constant ERR-AUCTION-NOT-ACTIVE (err u102))
(define-constant ERR-AUCTION-ENDED (err u103))
(define-constant ERR-BID-TOO-LOW (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-ALREADY-CLAIMED (err u106))
(define-constant ERR-NOT-WINNER (err u107))
(define-constant ERR-AUCTION-ACTIVE (err u108))
(define-constant ERR-INVALID-DURATION (err u109))
(define-constant ERR-LAND-ALREADY-EXISTS (err u110))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-BID-INCREMENT u10000) ;; Minimum bid increment in microSTX
(define-constant MAX-AUCTION-DURATION u2016) ;; Maximum auction duration in blocks (~2 weeks)
(define-constant MIN-AUCTION-DURATION u144) ;; Minimum auction duration in blocks (~24 hours)

;; Land status constants
(define-constant STATUS-REGISTERED u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-ENDED u2)
(define-constant STATUS-CLAIMED u3)

;; ============================================================================
;; DATA MAPS AND VARIABLES
;; ============================================================================

;; Global variables
(define-data-var next-land-id uint u1001)
(define-data-var contract-admin principal tx-sender)
(define-data-var total-lands-registered uint u0)
(define-data-var total-auctions-completed uint u0)

;; Map to store land parcel information
(define-map land-registry
  { land-id: uint }
  {
    title: (string-ascii 100),
    location: (string-ascii 200),
    starting-price: uint,
    current-highest-bid: uint,
    highest-bidder: (optional principal),
    auction-end-block: uint,
    status: uint,
    registered-by: principal,
    registered-at: uint,
    winner: (optional principal)
  }
)

;; Map to track all bids for each land parcel
(define-map bid-history
  { land-id: uint, bidder: principal }
  {
    bid-amount: uint,
    bid-block: uint,
    is-refunded: bool
  }
)

;; Map to track user's total locked funds across all active auctions
(define-map user-locked-funds
  { user: principal }
  { total-locked: uint }
)

;; Map to authorize government officials who can register land
(define-map authorized-registrars
  { registrar: principal }
  { authorized: bool, authorized-by: principal }
)

;; Map to track land ownership after successful auctions
(define-map land-ownership
  { land-id: uint }
  {
    owner: principal,
    acquired-at: uint,
    purchase-price: uint
  }
)

;; Map to store auction statistics
(define-map auction-stats
  { land-id: uint }
  {
    total-bids: uint,
    total-bidders: uint,
    average-bid: uint,
    auction-duration: uint
  }
)

;; ============================================================================
;; PRIVATE HELPER FUNCTIONS
;; ============================================================================

;; Check if a user is authorized to register land
(define-private (is-authorized-registrar (registrar principal))
  (default-to false 
    (get authorized 
      (map-get? authorized-registrars { registrar: registrar })
    )
  )
)

;; Calculate the minimum next bid amount
(define-private (calculate-min-next-bid (current-highest uint))
  (+ current-highest MIN-BID-INCREMENT)
)

;; Update user's locked funds
(define-private (update-user-locked-funds (user principal) (amount uint) (is-add bool))
  (let
    (
      (current-locked (default-to u0 
        (get total-locked 
          (map-get? user-locked-funds { user: user })
        )
      ))
      (new-locked (if is-add 
        (+ current-locked amount) 
        (if (>= current-locked amount) (- current-locked amount) u0)
      ))
    )
    (map-set user-locked-funds 
      { user: user } 
      { total-locked: new-locked }
    )
    new-locked
  )
)

;; Get current block height
(define-private (get-current-block)
  stacks-block-height
)

;; Check if auction is still active
(define-private (is-auction-active (land-info (tuple (title (string-ascii 100)) (location (string-ascii 200)) (starting-price uint) (current-highest-bid uint) (highest-bidder (optional principal)) (auction-end-block uint) (status uint) (registered-by principal) (registered-at uint) (winner (optional principal)))))
  (and 
    (is-eq (get status land-info) STATUS-ACTIVE)
    (< (get-current-block) (get auction-end-block land-info))
  )
)

;; Update auction statistics
(define-private (update-auction-stats (land-id uint) (bid-amount uint))
  (let
    (
      (current-stats (default-to 
        { total-bids: u0, total-bidders: u0, average-bid: u0, auction-duration: u0 }
        (map-get? auction-stats { land-id: land-id })
      ))
      (new-total-bids (+ (get total-bids current-stats) u1))
      (new-total-bidders (+ (get total-bidders current-stats) u1))
      (new-average (/ (+ (* (get average-bid current-stats) (get total-bids current-stats)) bid-amount) new-total-bids))
    )
    (map-set auction-stats 
      { land-id: land-id }
      {
        total-bids: new-total-bids,
        total-bidders: new-total-bidders,
        average-bid: new-average,
        auction-duration: (get auction-duration current-stats)
      }
    )
    true
  )
)

;; ============================================================================
;; ADMIN FUNCTIONS
;; ============================================================================

;; Authorize a government official to register land
(define-public (authorize-registrar (new-registrar principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-set authorized-registrars 
      { registrar: new-registrar } 
      { authorized: true, authorized-by: tx-sender }
    )
    (ok true)
  )
)

;; Revoke authorization for a registrar
(define-public (revoke-registrar (registrar principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (map-set authorized-registrars 
      { registrar: registrar } 
      { authorized: false, authorized-by: tx-sender }
    )
    (ok true)
  )
)

;; Update contract admin (only current admin)
(define-public (update-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

;; ============================================================================
;; LAND REGISTRATION FUNCTIONS
;; ============================================================================

;; Register a new land parcel for auction
(define-public (register-land (title (string-ascii 100)) (location (string-ascii 200)) (starting-price uint) (auction-duration uint))
  (let
    (
      (land-id (var-get next-land-id))
      (current-block (get-current-block))
    )
    ;; Validate inputs and authorization
    (asserts! (or (is-eq tx-sender (var-get contract-admin)) (is-authorized-registrar tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= auction-duration MIN-AUCTION-DURATION) (<= auction-duration MAX-AUCTION-DURATION)) ERR-INVALID-DURATION)
    (asserts! (> starting-price u0) ERR-BID-TOO-LOW)
    (asserts! (is-none (map-get? land-registry { land-id: land-id })) ERR-LAND-ALREADY-EXISTS)
    
    ;; Store land information
    (map-set land-registry 
      { land-id: land-id }
      {
        title: title,
        location: location,
        starting-price: starting-price,
        current-highest-bid: u0,
        highest-bidder: none,
        auction-end-block: (+ current-block auction-duration),
        status: STATUS-REGISTERED,
        registered-by: tx-sender,
        registered-at: current-block,
        winner: none
      }
    )
    
    ;; Initialize auction statistics
    (map-set auction-stats
      { land-id: land-id }
      {
        total-bids: u0,
        total-bidders: u0,
        average-bid: u0,
        auction-duration: auction-duration
      }
    )
    
    ;; Update counters
    (var-set next-land-id (+ land-id u1))
    (var-set total-lands-registered (+ (var-get total-lands-registered) u1))
    
    (ok land-id)
  )
)

;; Start an auction for a registered land parcel
(define-public (start-auction (land-id uint))
  (let
    (
      (land-info (unwrap! (map-get? land-registry { land-id: land-id }) ERR-LAND-NOT-FOUND))
    )
    ;; Check authorization and status
    (asserts! (or (is-eq tx-sender (var-get contract-admin)) 
                  (is-eq tx-sender (get registered-by land-info))) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status land-info) STATUS-REGISTERED) ERR-AUCTION-ACTIVE)
    
    ;; Update land status to active
    (map-set land-registry
      { land-id: land-id }
      (merge land-info { status: STATUS-ACTIVE })
    )
    
    (ok true)
  )
)

;; ============================================================================
;; BIDDING FUNCTIONS
;; ============================================================================

;; Place a bid on an active land auction
(define-public (place-bid (land-id uint) (bid-amount uint))
  (let
    (
      (land-info (unwrap! (map-get? land-registry { land-id: land-id }) ERR-LAND-NOT-FOUND))
      (current-block (get-current-block))
      (current-highest (get current-highest-bid land-info))
      (min-bid (if (is-eq current-highest u0) 
                  (get starting-price land-info) 
                  (calculate-min-next-bid current-highest)
               ))
    )
    ;; Validate auction status and bid
    (asserts! (is-auction-active land-info) ERR-AUCTION-NOT-ACTIVE)
    (asserts! (>= bid-amount min-bid) ERR-BID-TOO-LOW)
    (asserts! (>= (stx-get-balance tx-sender) bid-amount) ERR-INSUFFICIENT-FUNDS)
    
    ;; Process the bid
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    
    ;; Refund previous highest bidder if exists
    (match (get highest-bidder land-info)
      previous-bidder
      (begin
        (try! (as-contract (stx-transfer? current-highest tx-sender previous-bidder)))
        (update-user-locked-funds previous-bidder current-highest false)
        true
      )
      true
    )
    
    ;; Update land registry with new highest bid
    (map-set land-registry
      { land-id: land-id }
      (merge land-info {
        current-highest-bid: bid-amount,
        highest-bidder: (some tx-sender)
      })
    )
    
    ;; Record bid history
    (map-set bid-history
      { land-id: land-id, bidder: tx-sender }
      {
        bid-amount: bid-amount,
        bid-block: current-block,
        is-refunded: false
      }
    )
    
    ;; Update user locked funds and statistics
    (update-user-locked-funds tx-sender bid-amount true)
    (update-auction-stats land-id bid-amount)
    
    (ok true)
  )
)

;; ============================================================================
;; AUCTION COMPLETION FUNCTIONS
;; ============================================================================

;; End an auction and determine the winner
(define-public (end-auction (land-id uint))
  (let
    (
      (land-info (unwrap! (map-get? land-registry { land-id: land-id }) ERR-LAND-NOT-FOUND))
      (current-block (get-current-block))
    )
    ;; Validate auction can be ended
    (asserts! (is-eq (get status land-info) STATUS-ACTIVE) ERR-AUCTION-NOT-ACTIVE)
    (asserts! (>= current-block (get auction-end-block land-info)) ERR-AUCTION-ACTIVE)
    
    ;; Update auction status
    (map-set land-registry
      { land-id: land-id }
      (merge land-info {
        status: STATUS-ENDED,
        winner: (get highest-bidder land-info)
      })
    )
    
    ;; Update completion counter
    (var-set total-auctions-completed (+ (var-get total-auctions-completed) u1))
    
    (ok (get highest-bidder land-info))
  )
)

;; Claim land ownership after winning an auction
(define-public (claim-land (land-id uint))
  (let
    (
      (land-info (unwrap! (map-get? land-registry { land-id: land-id }) ERR-LAND-NOT-FOUND))
      (current-block (get-current-block))
    )
    ;; Validate claim eligibility
    (asserts! (is-eq (get status land-info) STATUS-ENDED) ERR-AUCTION-ACTIVE)
    (asserts! (is-eq (some tx-sender) (get winner land-info)) ERR-NOT-WINNER)
    
    ;; Update ownership records
    (map-set land-ownership
      { land-id: land-id }
      {
        owner: tx-sender,
        acquired-at: current-block,
        purchase-price: (get current-highest-bid land-info)
      }
    )
    
    ;; Update land status to claimed
    (map-set land-registry
      { land-id: land-id }
      (merge land-info { status: STATUS-CLAIMED })
    )
    
    ;; Update user locked funds
    (update-user-locked-funds tx-sender (get current-highest-bid land-info) false)
    
    (ok true)
  )
)

;; ============================================================================
;; READ-ONLY FUNCTIONS
;; ============================================================================

;; Get land information
(define-read-only (get-land-info (land-id uint))
  (map-get? land-registry { land-id: land-id })
)

;; Get auction statistics
(define-read-only (get-auction-stats (land-id uint))
  (map-get? auction-stats { land-id: land-id })
)

;; Get land ownership information
(define-read-only (get-land-owner (land-id uint))
  (map-get? land-ownership { land-id: land-id })
)

;; Get user's locked funds
(define-read-only (get-user-locked-funds (user principal))
  (default-to u0 
    (get total-locked 
      (map-get? user-locked-funds { user: user })
    )
  )
)

;; Get bid history for a user on specific land
(define-read-only (get-user-bid (land-id uint) (bidder principal))
  (map-get? bid-history { land-id: land-id, bidder: bidder })
)

;; Check if user is authorized registrar
(define-read-only (is-registrar-authorized (registrar principal))
  (is-authorized-registrar registrar)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-lands-registered: (var-get total-lands-registered),
    total-auctions-completed: (var-get total-auctions-completed),
    next-land-id: (var-get next-land-id),
    contract-admin: (var-get contract-admin)
  }
)

;; Get minimum next bid for a land parcel
(define-read-only (get-min-next-bid (land-id uint))
  (match (map-get? land-registry { land-id: land-id })
    land-info
    (let
      ((current-highest (get current-highest-bid land-info)))
      (ok (if (is-eq current-highest u0) 
             (get starting-price land-info) 
             (calculate-min-next-bid current-highest)
          ))
    )
    ERR-LAND-NOT-FOUND
  )
)

;; Check if auction is currently active
(define-read-only (is-auction-currently-active (land-id uint))
  (match (map-get? land-registry { land-id: land-id })
    land-info (ok (is-auction-active land-info))
    ERR-LAND-NOT-FOUND
  )
)

