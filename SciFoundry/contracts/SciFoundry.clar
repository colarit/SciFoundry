;; SciFoundry
;; A decentralized science grant platform with phase-based releases and backer quorum

;; Constants (tuned for a different feel)
(define-constant ADMIN_STEWARD tx-sender)
(define-constant MIN_BACKER_STAKE u300)
(define-constant REVIEW_WINDOW u960) ;; ~10 days in blocks
(define-constant BACKER_QUORUM u620) ;; 62.0% represented as 620/1000
(define-constant MAX_GRANT_BUDGET u800000000)
(define-constant MIN_THESIS_LENGTH u12)
(define-constant MIN_METHODS_LENGTH u30)

;; Error codes (mirroring structure, different semantics)
(define-constant ERR_STEWARD_ONLY (err u500))
(define-constant ERR_INVALID_GRANT (err u501))
(define-constant ERR_DUPLICATE_BALLOT (err u502))
(define-constant ERR_INSUFFICIENT_STAKE (err u503))
(define-constant ERR_REVIEW_CLOSED (err u504))
(define-constant ERR_PHASE_INVALID (err u505))
(define-constant ERR_GRANT_NOT_FUNDED (err u506))
(define-constant ERR_INVALID_BUDGET (err u507))
(define-constant ERR_INVALID_PHASE_COUNT (err u508))
(define-constant ERR_INVALID_THESIS (err u509))
(define-constant ERR_INVALID_METHODS (err u510))

;; Data Maps and Variables
(define-map ResearchGrants
    { grant-id: uint }
    {
        scientist: principal,
        thesis-title: (string-ascii 100),
        methods-outline: (string-ascii 500),
        total-grant: uint,
        phase-count: uint,
        current-phase: uint,
        proposal-burn-block: uint,
        review-deadline: uint,
        status: (string-ascii 20),
        total-endorsed: uint,
        total-skepticism: uint,
        total-backer-weight: uint
    }
)

(define-map ExperimentPhases
    { grant-id: uint, phase-id: uint }
    {
        phase-budget: uint,
        phase-plan: (string-ascii 200),
        status: (string-ascii 20),
        results-link: (optional (string-ascii 200))
    }
)

(define-map BackerBallots
    { grant-id: uint, backer: principal }
    {
        stake-amount: uint,
        endorses-grant: bool,
        committed-amount: uint
    }
)

(define-map BackerTotals
    { backer: principal }
    { total-committed: uint }
)

(define-data-var grant-counter uint u0)

;; Helper function to get current burn block height
(define-private (now)
    burn-block-height
)

;; Private functions
(define-private (is-steward)
    (is-eq tx-sender ADMIN_STEWARD)
)

(define-private (weight-from-stake (stake-amount uint))
    ;; Direct-proportional voting weight (can evolve later)
    stake-amount
)

(define-private (is-valid-grant-id (grant-id uint))
    (and (> grant-id u0) (<= grant-id (var-get grant-counter)))
)

(define-private (is-valid-phase-id (phase-id uint) (phase-count uint))
    (< phase-id phase-count)
)

(define-private (is-valid-budget (amount uint))
    (and (> amount u0) (<= amount MAX_GRANT_BUDGET))
)

(define-private (valid-thesis (thesis (string-ascii 100)))
    (>= (len thesis) MIN_THESIS_LENGTH)
)

(define-private (valid-methods (methods (string-ascii 500)))
    (>= (len methods) MIN_METHODS_LENGTH)
)

(define-private (validate-ballot (endorses bool))
    (if endorses true false)
)

(define-private (accumulate-backers (endorses bool) (weight uint) (grant-snapshot (tuple (total-endorsed uint) (total-skepticism uint) (total-backer-weight uint))))
    (let (
        (safe-choice (validate-ballot endorses))
        (endorsed (get total-endorsed grant-snapshot))
        (skeptic (get total-skepticism grant-snapshot))
        (agg (get total-backer-weight grant-snapshot))
    )
        {
            total-endorsed: (if safe-choice (+ endorsed weight) endorsed),
            total-skepticism: (if safe-choice skeptic (+ skeptic weight)),
            total-backer-weight: (+ agg weight)
        }
    )
)

(define-private (merge-grant-tallies (grant {
        scientist: principal,
        thesis-title: (string-ascii 100),
        methods-outline: (string-ascii 500),
        total-grant: uint,
        phase-count: uint,
        current-phase: uint,
        proposal-burn-block: uint,
        review-deadline: uint,
        status: (string-ascii 20),
        total-endorsed: uint,
        total-skepticism: uint,
        total-backer-weight: uint
    })
    (updates {
        total-endorsed: uint,
        total-skepticism: uint,
        total-backer-weight: uint
    }))
    (merge grant
        {
            total-endorsed: (get total-endorsed updates),
            total-skepticism: (get total-skepticism updates),
            total-backer-weight: (get total-backer-weight updates)
        }
    )
)

;; Public entrypoints

(define-public (propose-grant (thesis-title (string-ascii 100))
                              (methods-outline (string-ascii 500))
                              (total-grant uint)
                              (phase-count uint))
    (begin
        (asserts! (valid-thesis thesis-title) ERR_INVALID_THESIS)
        (asserts! (valid-methods methods-outline) ERR_INVALID_METHODS)
        (asserts! (is-valid-budget total-grant) ERR_INVALID_BUDGET)
        (asserts! (and (> phase-count u0) (<= phase-count u6)) ERR_INVALID_PHASE_COUNT)

        (let (
              (new-id (+ (var-get grant-counter) u1))
              (h (now))
        )
            (map-set ResearchGrants
                { grant-id: new-id }
                {
                    scientist: tx-sender,
                    thesis-title: thesis-title,
                    methods-outline: methods-outline,
                    total-grant: total-grant,
                    phase-count: phase-count,
                    current-phase: u0,
                    proposal-burn-block: h,
                    review-deadline: (+ h REVIEW_WINDOW),
                    status: "REVIEW",
                    total-endorsed: u0,
                    total-skepticism: u0,
                    total-backer-weight: u0
                }
            )
            (var-set grant-counter new-id)
            (ok new-id)
        )
    )
)

(define-public (draft-experiment-phase (grant-id uint)
                                       (phase-id uint)
                                       (phase-budget uint)
                                       (phase-plan (string-ascii 200)))
    (begin
        (asserts! (>= (len phase-plan) MIN_METHODS_LENGTH) ERR_INVALID_METHODS)
        (let ((grant (unwrap! (map-get? ResearchGrants {grant-id: grant-id}) ERR_INVALID_GRANT)))
            (asserts! (is-valid-grant-id grant-id) ERR_INVALID_GRANT)
            (asserts! (is-valid-budget phase-budget) ERR_INVALID_BUDGET)
            (asserts! (is-valid-phase-id phase-id (get phase-count grant)) ERR_PHASE_INVALID)
            (asserts! (is-eq (get scientist grant) tx-sender) ERR_STEWARD_ONLY)

            (map-set ExperimentPhases
                { grant-id: grant-id, phase-id: phase-id }
                {
                    phase-budget: phase-budget,
                    phase-plan: phase-plan,
                    status: "PREPARING",
                    results-link: none
                }
            )
            (ok true)
        )
    )
)

(define-public (cast-backer-ballot (grant-id uint) (endorse bool) (stake-amount uint))
    (let (
        (grant (unwrap! (map-get? ResearchGrants {grant-id: grant-id}) ERR_INVALID_GRANT))
        (h (now))
        (weight (weight-from-stake stake-amount))
        (choice (validate-ballot endorse))
    )
        (asserts! (is-valid-grant-id grant-id) ERR_INVALID_GRANT)
        (asserts! (>= stake-amount MIN_BACKER_STAKE) ERR_INSUFFICIENT_STAKE)
        (asserts! (<= h (get review-deadline grant)) ERR_REVIEW_CLOSED)
        (asserts! (is-none (map-get? BackerBallots {grant-id: grant-id, backer: tx-sender})) ERR_DUPLICATE_BALLOT)

        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))

        (map-set BackerBallots
            {grant-id: grant-id, backer: tx-sender}
            {
                stake-amount: stake-amount,
                endorses-grant: choice,
                committed-amount: stake-amount
            }
        )

        (let (
            (totals (accumulate-backers
                choice
                weight
                {
                    total-endorsed: (get total-endorsed grant),
                    total-skepticism: (get total-skepticism grant),
                    total-backer-weight: (get total-backer-weight grant)
                }
            ))
        )
            (map-set ResearchGrants
                {grant-id: grant-id}
                (merge-grant-tallies grant totals)
            )
            (ok true)
        )
    )
)

(define-public (submit-results (grant-id uint) (phase-id uint) (results (string-ascii 200)))
    (let (
        (grant (unwrap! (map-get? ResearchGrants {grant-id: grant-id}) ERR_INVALID_GRANT))
        (phase (unwrap! (map-get? ExperimentPhases {grant-id: grant-id, phase-id: phase-id}) ERR_PHASE_INVALID))
    )
        (asserts! (is-valid-grant-id grant-id) ERR_INVALID_GRANT)
        (asserts! (is-valid-phase-id phase-id (get phase-count grant)) ERR_PHASE_INVALID)
        (asserts! (is-eq (get scientist grant) tx-sender) ERR_STEWARD_ONLY)
        (asserts! (is-eq phase-id (get current-phase grant)) ERR_PHASE_INVALID)

        (map-set ExperimentPhases
            {grant-id: grant-id, phase-id: phase-id}
            (merge phase
                {
                    status: "PEER_REVIEW",
                    results-link: (some results)
                }
            )
        )
        (ok true)
    )
)

(define-public (authorize-phase-payout (grant-id uint) (phase-id uint))
    (let (
        (grant (unwrap! (map-get? ResearchGrants {grant-id: grant-id}) ERR_INVALID_GRANT))
        (phase (unwrap! (map-get? ExperimentPhases {grant-id: grant-id, phase-id: phase-id}) ERR_PHASE_INVALID))
    )
        (asserts! (is-valid-grant-id grant-id) ERR_INVALID_GRANT)
        (asserts! (is-valid-phase-id phase-id (get phase-count grant)) ERR_PHASE_INVALID)
        (asserts! (is-steward) ERR_STEWARD_ONLY)

        (try! (as-contract (stx-transfer? (get phase-budget phase) tx-sender (get scientist grant))))

        (map-set ExperimentPhases
            {grant-id: grant-id, phase-id: phase-id}
            (merge phase {status: "RELEASED"})
        )

        (map-set ResearchGrants
            {grant-id: grant-id}
            (merge grant
                {
                    current-phase: (+ phase-id u1),
                    status: (if (>= (+ phase-id u1) (get phase-count grant))
                        "COMPLETED"
                        "REVIEW"
                    )
                }
            )
        )
        (ok true)
    )
)

;; Read-only view functions
(define-read-only (get-grant (grant-id uint))
    (map-get? ResearchGrants {grant-id: grant-id})
)

(define-read-only (get-phase (grant-id uint) (phase-id uint))
    (map-get? ExperimentPhases {grant-id: grant-id, phase-id: phase-id})
)

(define-read-only (get-backer-ballot (grant-id uint) (backer principal))
    (map-get? BackerBallots {grant-id: grant-id, backer: backer})
)

(define-read-only (get-grant-outcome (grant-id uint))
    (let ((grant (unwrap! (map-get? ResearchGrants {grant-id: grant-id}) ERR_INVALID_GRANT))
          (h (now)))
        (asserts! (is-valid-grant-id grant-id) ERR_INVALID_GRANT)
        (if (>= h (get review-deadline grant))
            (let (
                (total-weight (get total-backer-weight grant))
                (endorsed (get total-endorsed grant))
            )
                (if (and
                    (> total-weight u0)
                    (>= (* endorsed u1000) (* total-weight BACKER_QUORUM))
                )
                    (ok "FUNDED")
                    (ok "REJECTED")
                )
            )
            (ok "REVIEW_ACTIVE")
        )
    )
)

(define-read-only (get-grant-counter)
    (var-get grant-counter)
)

(define-read-only (get-backer-totals (backer principal))
    (default-to { total-committed: u0 } (map-get? BackerTotals { backer: backer }))
)
