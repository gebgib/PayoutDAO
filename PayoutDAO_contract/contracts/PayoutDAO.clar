;; title: PayoutDAO
;; version: 1.0.0
;; summary: Dividend allocation protocol with investor voting mechanism
;; description: A DAO that manages dividend distribution to investors based on their share holdings
;; with a voting mechanism for approving dividend distribution proposals.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-investor (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-proposal-not-found (err u103))
(define-constant err-proposal-expired (err u104))
(define-constant err-proposal-not-passed (err u105))
(define-constant err-already-voted (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-proposal-already-executed (err u108))
(define-constant err-no-shares (err u109))
(define-constant err-already-claimed (err u110))

;; Voting period in blocks (approximately 1 week at 10 min/block)
(define-constant voting-period u1008)

;; Minimum quorum: 51% of total shares must vote
(define-constant quorum-percentage u51)

;; data vars
(define-data-var total-shares uint u0)
(define-data-var proposal-nonce uint u0)
(define-data-var dividend-pool uint u0)

;; data maps
;; Track investor shares
(define-map investors principal uint)

;; Track dividend distribution proposals
(define-map proposals
    uint
    {
        proposer: principal,
        amount: uint,
        start-block: uint,
        end-block: uint,
        yes-votes: uint,
        no-votes: uint,
        executed: bool,
        description: (string-ascii 256)
    }
)

;; Track votes for each proposal
(define-map votes
    {proposal-id: uint, voter: principal}
    {vote: bool, shares: uint}
)

;; Track dividend claims for each distribution
(define-map dividend-claims
    {proposal-id: uint, investor: principal}
    bool
)

;; public functions

;; Add an investor with shares (owner only)
(define-public (add-investor (investor principal) (shares uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> shares u0) err-invalid-amount)

        (let ((current-shares (default-to u0 (map-get? investors investor))))
            (map-set investors investor (+ current-shares shares))
            (var-set total-shares (+ (var-get total-shares) shares))
            (ok true)
        )
    )
)

;; Deposit funds into the dividend pool
(define-public (deposit-to-pool (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set dividend-pool (+ (var-get dividend-pool) amount))
        (ok true)
    )
)

;; Create a new dividend distribution proposal
(define-public (create-proposal (amount uint) (description (string-ascii 256)))
    (let
        (
            (investor-shares (unwrap! (map-get? investors tx-sender) err-not-investor))
            (proposal-id (var-get proposal-nonce))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height voting-period))
        )
        (asserts! (> investor-shares u0) err-no-shares)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (var-get dividend-pool)) err-insufficient-balance)

        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                amount: amount,
                start-block: start-block,
                end-block: end-block,
                yes-votes: u0,
                no-votes: u0,
                executed: false,
                description: description
            }
        )

        (var-set proposal-nonce (+ proposal-id u1))
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-yes bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (voter-shares (unwrap! (map-get? investors tx-sender) err-not-investor))
            (vote-key {proposal-id: proposal-id, voter: tx-sender})
        )
        (asserts! (> voter-shares u0) err-no-shares)
        (asserts! (is-none (map-get? votes vote-key)) err-already-voted)
        (asserts! (< stacks-block-height (get end-block proposal)) err-proposal-expired)

        ;; Record the vote
        (map-set votes vote-key {vote: vote-yes, shares: voter-shares})

        ;; Update vote counts
        (map-set proposals proposal-id
            (merge proposal
                {
                    yes-votes: (if vote-yes (+ (get yes-votes proposal) voter-shares) (get yes-votes proposal)),
                    no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) voter-shares))
                }
            )
        )

        (ok true)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
        )
        (asserts! (>= stacks-block-height (get end-block proposal)) err-proposal-expired)
        (asserts! (not (get executed proposal)) err-proposal-already-executed)
        (asserts! (is-proposal-passed proposal-id) err-proposal-not-passed)

        ;; Mark proposal as executed
        (map-set proposals proposal-id (merge proposal {executed: true}))

        (ok true)
    )
)

;; Claim dividend from an executed proposal
(define-public (claim-dividend (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (investor-shares (unwrap! (map-get? investors tx-sender) err-not-investor))
            (claim-key {proposal-id: proposal-id, investor: tx-sender})
        )
        (asserts! (> investor-shares u0) err-no-shares)
        (asserts! (get executed proposal) err-proposal-not-passed)
        (asserts! (is-none (map-get? dividend-claims claim-key)) err-already-claimed)

        ;; Calculate dividend amount proportional to shares
        (let
            (
                (dividend-amount (/ (* (get amount proposal) investor-shares) (var-get total-shares)))
            )
            (asserts! (> dividend-amount u0) err-invalid-amount)

            ;; Mark as claimed
            (map-set dividend-claims claim-key true)

            ;; Transfer dividend
            (try! (as-contract (stx-transfer? dividend-amount tx-sender tx-sender)))

            ;; Update dividend pool
            (var-set dividend-pool (- (var-get dividend-pool) dividend-amount))

            (ok dividend-amount)
        )
    )
)

;; read only functions

;; Get investor shares
(define-read-only (get-investor-shares (investor principal))
    (ok (default-to u0 (map-get? investors investor)))
)

;; Get total shares
(define-read-only (get-total-shares)
    (ok (var-get total-shares))
)

;; Get dividend pool balance
(define-read-only (get-dividend-pool)
    (ok (var-get dividend-pool))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (ok (map-get? votes {proposal-id: proposal-id, voter: voter}))
)

;; Check if proposal has passed
(define-read-only (is-proposal-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
                (quorum-required (/ (* (var-get total-shares) quorum-percentage) u100))
            )
            (and
                (>= total-votes quorum-required)
                (> (get yes-votes proposal) (get no-votes proposal))
            )
        )
        false
    )
)

;; Check if investor has claimed dividend
(define-read-only (has-claimed (proposal-id uint) (investor principal))
    (ok (default-to false (map-get? dividend-claims {proposal-id: proposal-id, investor: investor})))
)

;; Calculate potential dividend for an investor
(define-read-only (calculate-dividend (proposal-id uint) (investor principal))
    (match (map-get? proposals proposal-id)
        proposal
        (match (map-get? investors investor)
            investor-shares
            (ok (/ (* (get amount proposal) investor-shares) (var-get total-shares)))
            (ok u0)
        )
        (ok u0)
    )
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-nonce))
)
