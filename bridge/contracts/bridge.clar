;; BitBridge Exchange - Cross-chain DEX on Stacks
;; A decentralized exchange for swapping tokens across chains with liquidity pools

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-insufficient-liquidity (err u103))
(define-constant err-slippage-too-high (err u104))
(define-constant err-pool-exists (err u105))
(define-constant err-pool-not-found (err u106))
(define-constant err-invalid-token (err u107))
(define-constant err-paused (err u108))

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var fee-rate uint u30) ;; 0.3% fee (30 basis points)
(define-data-var protocol-fee-destination principal contract-owner)

;; Data Maps
(define-map liquidity-pools
  { token-x: principal, token-y: principal }
  {
    reserve-x: uint,
    reserve-y: uint,
    total-liquidity: uint,
    fee-accumulated-x: uint,
    fee-accumulated-y: uint
  }
)

(define-map liquidity-provider-shares
  { provider: principal, token-x: principal, token-y: principal }
  { shares: uint }
)

(define-map supported-tokens
  principal
  { 
    enabled: bool,
    symbol: (string-ascii 10),
    decimals: uint
  }
)

;; Read-only functions
(define-read-only (get-pool-details (token-x principal) (token-y principal))
  (map-get? liquidity-pools { token-x: token-x, token-y: token-y })
)

(define-read-only (get-user-liquidity (user principal) (token-x principal) (token-y principal))
  (default-to { shares: u0 }
    (map-get? liquidity-provider-shares { provider: user, token-x: token-x, token-y: token-y }))
)

(define-read-only (calculate-swap-output (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let (
    (amount-in-with-fee (- amount-in (/ (* amount-in (var-get fee-rate)) u10000)))
    (numerator (* amount-in-with-fee reserve-out))
    (denominator (+ reserve-in amount-in-with-fee))
  )
    (ok (/ numerator denominator))
  )
)

(define-read-only (get-fee-rate)
  (ok (var-get fee-rate))
)

(define-read-only (is-paused)
  (ok (var-get contract-paused))
)

(define-read-only (is-token-supported (token principal))
  (match (map-get? supported-tokens token)
    token-info (ok (get enabled token-info))
    (ok false)
  )
)

;; Private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (check-not-paused)
  (if (var-get contract-paused)
    err-paused
    (ok true)
  )
)

(define-private (sqrt (n uint))
  ;; Simple integer square root approximation
  (if (<= n u1)
    n
    (let ((x (/ n u2)))
      (/ (+ x (/ n x)) u2)
    )
  )
)

;; Public functions - Admin
(define-public (set-pause-status (paused bool))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set contract-paused paused)
    (ok true)
  )
)

(define-public (set-fee-rate (new-fee uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount) ;; Max 10% fee
    (var-set fee-rate new-fee)
    (ok true)
  )
)

(define-public (add-supported-token (token principal) (symbol (string-ascii 10)) (decimals uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set supported-tokens token { enabled: true, symbol: symbol, decimals: decimals }))
  )
)

(define-public (remove-supported-token (token principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-delete supported-tokens token))
  )
)

;; Public functions - Liquidity Provider
(define-public (create-pool (token-x principal) (token-y principal) (amount-x uint) (amount-y uint))
  (let (
    (pool-check (map-get? liquidity-pools { token-x: token-x, token-y: token-y }))
    (initial-liquidity (sqrt (* amount-x amount-y)))
  )
    (asserts! (is-none pool-check) err-pool-exists)
    (try! (check-not-paused))
    (asserts! (> amount-x u0) err-invalid-amount)
    (asserts! (> amount-y u0) err-invalid-amount)
    (asserts! (> initial-liquidity u0) err-invalid-amount)
    
    ;; Create the pool
    (map-set liquidity-pools
      { token-x: token-x, token-y: token-y }
      {
        reserve-x: amount-x,
        reserve-y: amount-y,
        total-liquidity: initial-liquidity,
        fee-accumulated-x: u0,
        fee-accumulated-y: u0
      }
    )
    
    ;; Assign liquidity shares to provider
    (map-set liquidity-provider-shares
      { provider: tx-sender, token-x: token-x, token-y: token-y }
      { shares: initial-liquidity }
    )
    
    (ok initial-liquidity)
  )
)

(define-public (add-liquidity (token-x principal) (token-y principal) (amount-x uint) (amount-y uint) (min-liquidity uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { token-x: token-x, token-y: token-y }) err-pool-not-found))
    (reserve-x (get reserve-x pool))
    (reserve-y (get reserve-y pool))
    (total-liquidity (get total-liquidity pool))
    (liquidity-x (/ (* amount-x total-liquidity) reserve-x))
    (liquidity-y (/ (* amount-y total-liquidity) reserve-y))
    (liquidity-minted (if (< liquidity-x liquidity-y) liquidity-x liquidity-y))
    (current-shares (get shares (get-user-liquidity tx-sender token-x token-y)))
  )
    (try! (check-not-paused))
    (asserts! (>= liquidity-minted min-liquidity) err-slippage-too-high)
    (asserts! (> liquidity-minted u0) err-invalid-amount)
    
    ;; Update pool reserves
    (map-set liquidity-pools
      { token-x: token-x, token-y: token-y }
      (merge pool {
        reserve-x: (+ reserve-x amount-x),
        reserve-y: (+ reserve-y amount-y),
        total-liquidity: (+ total-liquidity liquidity-minted)
      })
    )
    
    ;; Update provider shares
    (map-set liquidity-provider-shares
      { provider: tx-sender, token-x: token-x, token-y: token-y }
      { shares: (+ current-shares liquidity-minted) }
    )
    
    (ok liquidity-minted)
  )
)

(define-public (remove-liquidity (token-x principal) (token-y principal) (liquidity-amount uint) (min-x uint) (min-y uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { token-x: token-x, token-y: token-y }) err-pool-not-found))
    (user-shares (get shares (get-user-liquidity tx-sender token-x token-y)))
    (total-liquidity (get total-liquidity pool))
    (reserve-x (get reserve-x pool))
    (reserve-y (get reserve-y pool))
    (amount-x (/ (* liquidity-amount reserve-x) total-liquidity))
    (amount-y (/ (* liquidity-amount reserve-y) total-liquidity))
  )
    (try! (check-not-paused))
    (asserts! (<= liquidity-amount user-shares) err-not-authorized)
    (asserts! (>= amount-x min-x) err-slippage-too-high)
    (asserts! (>= amount-y min-y) err-slippage-too-high)
    
    ;; Update pool reserves
    (map-set liquidity-pools
      { token-x: token-x, token-y: token-y }
      (merge pool {
        reserve-x: (- reserve-x amount-x),
        reserve-y: (- reserve-y amount-y),
        total-liquidity: (- total-liquidity liquidity-amount)
      })
    )
    
    ;; Update provider shares
    (map-set liquidity-provider-shares
      { provider: tx-sender, token-x: token-x, token-y: token-y }
      { shares: (- user-shares liquidity-amount) }
    )
    
    (ok { amount-x: amount-x, amount-y: amount-y })
  )
)

;; Public functions - Trading
(define-public (swap-exact-x-for-y (token-x principal) (token-y principal) (amount-x uint) (min-y uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { token-x: token-x, token-y: token-y }) err-pool-not-found))
    (reserve-x (get reserve-x pool))
    (reserve-y (get reserve-y pool))
    (amount-y (unwrap! (calculate-swap-output amount-x reserve-x reserve-y) err-invalid-amount))
    (fee-amount (/ (* amount-x (var-get fee-rate)) u10000))
  )
    (try! (check-not-paused))
    (asserts! (> amount-x u0) err-invalid-amount)
    (asserts! (>= amount-y min-y) err-slippage-too-high)
    (asserts! (> reserve-y amount-y) err-insufficient-liquidity)
    
    ;; Update pool reserves
    (map-set liquidity-pools
      { token-x: token-x, token-y: token-y }
      (merge pool {
        reserve-x: (+ reserve-x amount-x),
        reserve-y: (- reserve-y amount-y),
        fee-accumulated-x: (+ (get fee-accumulated-x pool) fee-amount)
      })
    )
    
    (ok amount-y)
  )
)

(define-public (swap-exact-y-for-x (token-x principal) (token-y principal) (amount-y uint) (min-x uint))
  (let (
    (pool (unwrap! (map-get? liquidity-pools { token-x: token-x, token-y: token-y }) err-pool-not-found))
    (reserve-x (get reserve-x pool))
    (reserve-y (get reserve-y pool))
    (amount-x (unwrap! (calculate-swap-output amount-y reserve-y reserve-x) err-invalid-amount))
    (fee-amount (/ (* amount-y (var-get fee-rate)) u10000))
  )
    (try! (check-not-paused))
    (asserts! (> amount-y u0) err-invalid-amount)
    (asserts! (>= amount-x min-x) err-slippage-too-high)
    (asserts! (> reserve-x amount-x) err-insufficient-liquidity)
    
    ;; Update pool reserves
    (map-set liquidity-pools
      { token-x: token-x, token-y: token-y }
      (merge pool {
        reserve-x: (- reserve-x amount-x),
        reserve-y: (+ reserve-y amount-y),
        fee-accumulated-y: (+ (get fee-accumulated-y pool) fee-amount)
      })
    )
    
    (ok amount-x)
  )
)