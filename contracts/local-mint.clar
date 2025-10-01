;; Local Mint Contract
;; Community-specific digital currency for hyperlocal economic circulation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u101))
(define-constant ERR-BUSINESS-NOT-FOUND (err u102))
(define-constant ERR-BUSINESS-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-COMMUNITY-NOT-FOUND (err u105))
(define-constant ERR-GOVERNANCE-REQUIRED (err u106))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u107))
(define-constant ERR-ALREADY-VOTED (err u108))
(define-constant ERR-VOTING-PERIOD-ENDED (err u109))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u110))
(define-constant ERR-PARTNER-NOT-VERIFIED (err u111))

;; Data Variables
(define-data-var community-counter uint u0)
(define-data-var business-counter uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var total-supply uint u0)
(define-data-var circulation-velocity uint u100) ;; Percentage of currency in active circulation

;; Community Currency Maps
(define-map communities
    { community-id: uint }
    {
        name: (string-ascii 50),
        currency-name: (string-ascii 20),
        currency-symbol: (string-ascii 5),
        admin: principal,
        total-issued: uint,
        circulation-target: uint,
        inflation-rate: uint,
        created-at: uint,
        is-active: bool
    }
)

(define-map user-balances
    { user: principal, community-id: uint }
    { balance: uint }
)

(define-map user-community-membership
    { user: principal }
    { community-id: uint, joined-at: uint, reputation: uint }
)

;; Business Partnership Maps
(define-map businesses
    { business-id: uint }
    {
        owner: principal,
        name: (string-ascii 100),
        category: (string-ascii 30),
        community-id: uint,
        is-verified: bool,
        acceptance-rate: uint,
        total-transactions: uint,
        reward-multiplier: uint,
        created-at: uint
    }
)

(define-map business-addresses
    { owner: principal }
    { business-id: uint }
)

(define-map business-incentives
    { business-id: uint, incentive-type: (string-ascii 20) }
    {
        reward-rate: uint,
        max-reward: uint,
        total-earned: uint,
        is-active: bool
    }
)

;; Economic Analytics Maps
(define-map circulation-stats
    { community-id: uint, period: uint }
    {
        total-transactions: uint,
        volume-transacted: uint,
        velocity-score: uint,
        business-participation: uint
    }
)

(define-map transaction-history
    { tx-id: uint }
    {
        from-user: principal,
        to-user: principal,
        amount: uint,
        community-id: uint,
        business-id: uint,
        transaction-type: (string-ascii 20),
        timestamp: uint
    }
)

;; Governance Maps
(define-map governance-proposals
    { proposal-id: uint }
    {
        proposer: principal,
        community-id: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposal-type: (string-ascii 30),
        new-value: uint,
        votes-for: uint,
        votes-against: uint,
        voting-deadline: uint,
        is-executed: bool,
        created-at: uint
    }
)

(define-map user-votes
    { user: principal, proposal-id: uint }
    { vote: bool, timestamp: uint }
)

;; Monetary Policy Maps
(define-map monetary-policy
    { community-id: uint }
    {
        base-interest-rate: uint,
        inflation-target: uint,
        max-supply: uint,
        issuance-mechanism: (string-ascii 30),
        stimulus-reserve: uint,
        last-policy-update: uint
    }
)

;; Public Functions

;; Create a new community currency
(define-public (create-community 
    (name (string-ascii 50))
    (currency-name (string-ascii 20))
    (currency-symbol (string-ascii 5))
    (initial-supply uint)
    (circulation-target uint)
    (inflation-rate uint)
)
    (let 
        (
            (new-community-id (+ (var-get community-counter) u1))
            (admin tx-sender)
        )
        ;; Create community record
        (map-set communities
            { community-id: new-community-id }
            {
                name: name,
                currency-name: currency-name,
                currency-symbol: currency-symbol,
                admin: admin,
                total-issued: initial-supply,
                circulation-target: circulation-target,
                inflation-rate: inflation-rate,
                created-at: block-height,
                is-active: true
            }
        )
        
        ;; Set initial user balance for admin
        (map-set user-balances
            { user: admin, community-id: new-community-id }
            { balance: initial-supply }
        )
        
        ;; Set user community membership
        (map-set user-community-membership
            { user: admin }
            { community-id: new-community-id, joined-at: block-height, reputation: u100 }
        )
        
        ;; Initialize monetary policy
        (map-set monetary-policy
            { community-id: new-community-id }
            {
                base-interest-rate: u5,
                inflation-target: inflation-rate,
                max-supply: (* initial-supply u10),
                issuance-mechanism: "community-governed",
                stimulus-reserve: (/ initial-supply u10),
                last-policy-update: block-height
            }
        )
        
        (var-set community-counter new-community-id)
        (var-set total-supply (+ (var-get total-supply) initial-supply))
        (ok new-community-id)
    )
)

;; Register a local business
(define-public (register-business
    (name (string-ascii 100))
    (category (string-ascii 30))
    (community-id uint)
)
    (let 
        (
            (new-business-id (+ (var-get business-counter) u1))
            (owner tx-sender)
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR-COMMUNITY-NOT-FOUND))
        )
        (asserts! (get is-active community) ERR-COMMUNITY-NOT-FOUND)
        (asserts! (is-none (map-get? business-addresses { owner: owner })) ERR-BUSINESS-ALREADY-EXISTS)
        
        ;; Create business record
        (map-set businesses
            { business-id: new-business-id }
            {
                owner: owner,
                name: name,
                category: category,
                community-id: community-id,
                is-verified: false,
                acceptance-rate: u0,
                total-transactions: u0,
                reward-multiplier: u100,
                created-at: block-height
            }
        )
        
        ;; Map owner to business ID
        (map-set business-addresses { owner: owner } { business-id: new-business-id })
        
        ;; Set default incentives
        (map-set business-incentives
            { business-id: new-business-id, incentive-type: "transaction-rewards" }
            {
                reward-rate: u2,
                max-reward: u1000,
                total-earned: u0,
                is-active: true
            }
        )
        
        (var-set business-counter new-business-id)
        (ok new-business-id)
    )
)

;; Transfer currency between users
(define-public (transfer
    (to principal)
    (amount uint)
    (community-id uint)
    (business-id uint)
)
    (let 
        (
            (from tx-sender)
            (from-balance (get-balance from community-id))
            (to-balance (get-balance to community-id))
        )
        (asserts! (>= from-balance amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        ;; Update balances
        (map-set user-balances
            { user: from, community-id: community-id }
            { balance: (- from-balance amount) }
        )
        
        (map-set user-balances
            { user: to, community-id: community-id }
            { balance: (+ to-balance amount) }
        )
        
        ;; Record transaction
        (unwrap! (record-transaction from to amount community-id business-id "transfer") (err u999))
        
        ;; Process business rewards if applicable
        (if (> business-id u0)
            (match (process-business-rewards business-id amount)
                success (ok true)
                error (err error)
            )
            (ok true)
        )
    )
)

;; Issue new currency (governance required)
(define-public (issue-currency
    (community-id uint)
    (amount uint)
    (recipient principal)
)
    (let 
        (
            (community (unwrap! (map-get? communities { community-id: community-id }) ERR-COMMUNITY-NOT-FOUND))
            (policy (unwrap! (map-get? monetary-policy { community-id: community-id }) ERR-COMMUNITY-NOT-FOUND))
            (current-supply (get total-issued community))
        )
        (asserts! (is-eq tx-sender (get admin community)) ERR-NOT-AUTHORIZED)
        (asserts! (<= (+ current-supply amount) (get max-supply policy)) ERR-INVALID-AMOUNT)
        
        ;; Update community supply
        (map-set communities
            { community-id: community-id }
            (merge community { total-issued: (+ current-supply amount) })
        )
        
        ;; Add to recipient balance
        (let ((recipient-balance (get-balance recipient community-id)))
            (map-set user-balances
                { user: recipient, community-id: community-id }
                { balance: (+ recipient-balance amount) }
            )
        )
        
        ;; Record issuance transaction
        (unwrap! (record-transaction CONTRACT-OWNER recipient amount community-id u0 "issuance") (err u999))
        (ok amount)
    )
)

;; Create governance proposal
(define-public (create-proposal
    (community-id uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (proposal-type (string-ascii 30))
    (new-value uint)
    (voting-period uint)
)
    (let 
        (
            (new-proposal-id (+ (var-get proposal-counter) u1))
            (proposer tx-sender)
            (user-rep (get-user-reputation proposer community-id))
        )
        (asserts! (>= user-rep u50) ERR-INSUFFICIENT-REPUTATION)
        
        (map-set governance-proposals
            { proposal-id: new-proposal-id }
            {
                proposer: proposer,
                community-id: community-id,
                title: title,
                description: description,
                proposal-type: proposal-type,
                new-value: new-value,
                votes-for: u0,
                votes-against: u0,
                voting-deadline: (+ block-height voting-period),
                is-executed: false,
                created-at: block-height
            }
        )
        
        (var-set proposal-counter new-proposal-id)
        (ok new-proposal-id)
    )
)

;; Vote on governance proposal
(define-public (vote-on-proposal
    (proposal-id uint)
    (vote bool)
)
    (let 
        (
            (proposal (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
            (voter tx-sender)
            (user-rep (get-user-reputation voter (get community-id proposal)))
        )
        (asserts! (is-none (map-get? user-votes { user: voter, proposal-id: proposal-id })) ERR-ALREADY-VOTED)
        (asserts! (< block-height (get voting-deadline proposal)) ERR-VOTING-PERIOD-ENDED)
        (asserts! (>= user-rep u10) ERR-INSUFFICIENT-REPUTATION)
        
        ;; Record vote
        (map-set user-votes
            { user: voter, proposal-id: proposal-id }
            { vote: vote, timestamp: block-height }
        )
        
        ;; Update proposal vote counts (weighted by reputation)
        (let ((vote-weight (/ user-rep u10)))
            (if vote
                (map-set governance-proposals
                    { proposal-id: proposal-id }
                    (merge proposal { votes-for: (+ (get votes-for proposal) vote-weight) })
                )
                (map-set governance-proposals
                    { proposal-id: proposal-id }
                    (merge proposal { votes-against: (+ (get votes-against proposal) vote-weight) })
                )
            )
        )
        (ok true)
    )
)

;; Verify business partnership
(define-public (verify-business (business-id uint))
    (let 
        (
            (business (unwrap! (map-get? businesses { business-id: business-id }) ERR-BUSINESS-NOT-FOUND))
            (community (unwrap! (map-get? communities { community-id: (get community-id business) }) ERR-COMMUNITY-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get admin community)) ERR-NOT-AUTHORIZED)
        
        (map-set businesses
            { business-id: business-id }
            (merge business { is-verified: true, reward-multiplier: u150 })
        )
        (ok true)
    )
)

;; Read-only Functions

;; Get user balance
(define-read-only (get-balance (user principal) (community-id uint))
    (default-to u0 (get balance (map-get? user-balances { user: user, community-id: community-id })))
)

;; Get community information
(define-read-only (get-community (community-id uint))
    (map-get? communities { community-id: community-id })
)

;; Get business information
(define-read-only (get-business (business-id uint))
    (map-get? businesses { business-id: business-id })
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal) (community-id uint))
    (let 
        ((membership (map-get? user-community-membership { user: user })))
        (if (is-some membership)
            (get reputation (unwrap-panic membership))
            u0
        )
    )
)

;; Get circulation statistics
(define-read-only (get-circulation-stats (community-id uint) (period uint))
    (map-get? circulation-stats { community-id: community-id, period: period })
)

;; Get monetary policy
(define-read-only (get-monetary-policy (community-id uint))
    (map-get? monetary-policy { community-id: community-id })
)

;; Get business by owner
(define-read-only (get-business-by-owner (owner principal))
    (map-get? business-addresses { owner: owner })
)

;; Private Functions

;; Record transaction for analytics
(define-private (record-transaction 
    (from-user principal)
    (to-user principal) 
    (amount uint)
    (community-id uint)
    (business-id uint)
    (tx-type (string-ascii 20))
)
    (let 
        (
            (tx-id (+ (get-total-transactions) u1))
        )
        (map-set transaction-history
            { tx-id: tx-id }
            {
                from-user: from-user,
                to-user: to-user,
                amount: amount,
                community-id: community-id,
                business-id: business-id,
                transaction-type: tx-type,
                timestamp: block-height
            }
        )
        (ok tx-id)
    )
)

;; Process business rewards
(define-private (process-business-rewards (business-id uint) (transaction-amount uint))
    (let 
        (
            (business (unwrap! (map-get? businesses { business-id: business-id }) ERR-BUSINESS-NOT-FOUND))
            (incentive (map-get? business-incentives { business-id: business-id, incentive-type: "transaction-rewards" }))
        )
        (if (and (get is-verified business) (is-some incentive))
            (let 
                (
                    (reward-info (unwrap-panic incentive))
                    (reward-amount (/ (* transaction-amount (get reward-rate reward-info)) u100))
                    (business-owner (get owner business))
                    (community-id (get community-id business))
                )
                (if (and (get is-active reward-info) (< (get total-earned reward-info) (get max-reward reward-info)))
                    (let 
                        (
                            (owner-balance (get-balance business-owner community-id))
                        )
                        ;; Add reward to business owner balance
                        (map-set user-balances
                            { user: business-owner, community-id: community-id }
                            { balance: (+ owner-balance reward-amount) }
                        )
                        
                        ;; Update incentive tracking
                        (map-set business-incentives
                            { business-id: business-id, incentive-type: "transaction-rewards" }
                            (merge reward-info { total-earned: (+ (get total-earned reward-info) reward-amount) })
                        )
                        (ok reward-amount)
                    )
                    (ok u0)
                )
            )
            (ok u0)
        )
    )
)

;; Get total transactions (helper function)
(define-private (get-total-transactions)
    ;; In a real implementation, this would track total transaction count
    ;; For now, returning a constant
    u0
)


;; title: local-mint
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

