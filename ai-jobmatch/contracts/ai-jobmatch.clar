;; AI JobMatch
;; Autonomous marketplace matching AI talent to jobs with escrow

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-not-authorized (err u502))
(define-constant err-invalid-status (err u503))
(define-constant err-insufficient-funds (err u504))

;; Data Variables
(define-data-var job-id-nonce uint u0)
(define-data-var application-id-nonce uint u0)

;; Data Maps
(define-map jobs
    uint
    {
        poster: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        budget: uint,
        milestones: uint,
        completed-milestones: uint,
        assigned-to: (optional principal),
        status: (string-ascii 20)
    }
)

(define-map applications
    uint
    {
        job-id: uint,
        applicant: principal,
        proposal: (string-ascii 500),
        status: (string-ascii 20),
        timestamp: uint
    }
)

(define-map milestones
    {job-id: uint, milestone-num: uint}
    {
        description: (string-ascii 200),
        amount: uint,
        completed: bool,
        paid: bool
    }
)

;; Read-only functions
(define-read-only (get-job (job-id uint))
    (map-get? jobs job-id)
)

(define-read-only (get-application (application-id uint))
    (map-get? applications application-id)
)

(define-read-only (get-milestone (job-id uint) (milestone-num uint))
    (map-get? milestones {job-id: job-id, milestone-num: milestone-num})
)

(define-read-only (get-next-job-id)
    (var-get job-id-nonce)
)

;; Public functions
;; #[allow(unchecked_data)]
(define-public (create-job 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (budget uint)
    (milestones-count uint))
    (let
        ((new-id (var-get job-id-nonce)))
        (asserts! (> budget u0) err-insufficient-funds)
        (try! (stx-transfer? budget tx-sender (as-contract tx-sender)))
        (map-set jobs new-id
            {
                poster: tx-sender,
                title: title,
                description: description,
                budget: budget,
                milestones: milestones-count,
                completed-milestones: u0,
                assigned-to: none,
                status: "open"
            }
        )
        (var-set job-id-nonce (+ new-id u1))
        (ok new-id)
    )
)

;; #[allow(unchecked_data)]
(define-public (apply-for-job (job-id uint) (proposal (string-ascii 500)))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found))
         (new-app-id (var-get application-id-nonce)))
        (asserts! (is-eq (get status job) "open") err-invalid-status)
        (map-set applications new-app-id
            {
                job-id: job-id,
                applicant: tx-sender,
                proposal: proposal,
                status: "pending",
                timestamp: stacks-block-height
            }
        )
        (var-set application-id-nonce (+ new-app-id u1))
        (ok new-app-id)
    )
)

;; #[allow(unchecked_data)]
(define-public (accept-application (application-id uint))
    (let
        ((application (unwrap! (map-get? applications application-id) err-not-found))
         (job (unwrap! (map-get? jobs (get job-id application)) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get status job) "open") err-invalid-status)
        (map-set jobs (get job-id application)
            (merge job {assigned-to: (some (get applicant application)), status: "in-progress"}))
        (map-set applications application-id
            (merge application {status: "accepted"}))
        (ok true)
    )
)

;; Cancel job (only if not assigned yet)
(define-public (cancel-job (job-id uint))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get status job) "open") err-invalid-status)
        (try! (as-contract (stx-transfer? (get budget job) tx-sender (get poster job))))
        (map-set jobs job-id (merge job {status: "cancelled"}))
        (ok true)
    )
)

;; Withdraw application
(define-public (withdraw-application (application-id uint))
    (let
        ((application (unwrap! (map-get? applications application-id) err-not-found)))
        (asserts! (is-eq tx-sender (get applicant application)) err-not-authorized)
        (asserts! (is-eq (get status application) "pending") err-invalid-status)
        (map-set applications application-id
            (merge application {status: "withdrawn"}))
        (ok true)
    )
)

;; Reject application
(define-public (reject-application (application-id uint))
    (let
        ((application (unwrap! (map-get? applications application-id) err-not-found))
         (job (unwrap! (map-get? jobs (get job-id application)) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get status application) "pending") err-invalid-status)
        (map-set applications application-id
            (merge application {status: "rejected"}))
        (ok true)
    )
)

;; #[allow(unchecked_data)]
(define-public (complete-milestone (job-id uint) (milestone-num uint))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq (some tx-sender) (get assigned-to job)) err-not-authorized)
        (asserts! (is-eq (get status job) "in-progress") err-invalid-status)
        (map-set milestones {job-id: job-id, milestone-num: milestone-num}
            {
                description: "",
                amount: (/ (get budget job) (get milestones job)),
                completed: true,
                paid: false
            }
        )
        (ok true)
    )
)

;; #[allow(unchecked_data)]
(define-public (release-milestone-payment (job-id uint) (milestone-num uint))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found))
         (milestone (unwrap! (map-get? milestones {job-id: job-id, milestone-num: milestone-num}) err-not-found))
         (worker (unwrap! (get assigned-to job) err-not-authorized)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (get completed milestone) err-invalid-status)
        (asserts! (not (get paid milestone)) err-invalid-status)
        (try! (as-contract (stx-transfer? (get amount milestone) tx-sender worker)))
        (map-set milestones {job-id: job-id, milestone-num: milestone-num}
            (merge milestone {paid: true}))
        (map-set jobs job-id
            (merge job {completed-milestones: (+ (get completed-milestones job) u1)}))
        (ok true)
    )
)

(define-public (complete-job (job-id uint))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get completed-milestones job) (get milestones job)) err-invalid-status)
        (map-set jobs job-id (merge job {status: "completed"}))
        (ok true)
    )
)

;; Add ratings and reviews map
(define-map ratings
    {job-id: uint, rater: principal}
    {
        rating: uint,
        review: (string-ascii 500),
        timestamp: uint
    }
)

;; Rate completed job (poster rates worker)
;; #[allow(unchecked_data)]
(define-public (rate-worker (job-id uint) (rating uint) (review (string-ascii 500)))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get status job) "completed") err-invalid-status)
        (asserts! (<= rating u5) (err u600))
        (asserts! (>= rating u1) (err u601))
        (map-set ratings {job-id: job-id, rater: tx-sender}
            {
                rating: rating,
                review: review,
                timestamp: stacks-block-height
            })
        (ok true)
    )
)

;; Rate completed job (worker rates poster)
;; #[allow(unchecked_data)]
(define-public (rate-poster (job-id uint) (rating uint) (review (string-ascii 500)))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq (some tx-sender) (get assigned-to job)) err-not-authorized)
        (asserts! (is-eq (get status job) "completed") err-invalid-status)
        (asserts! (<= rating u5) (err u600))
        (asserts! (>= rating u1) (err u601))
        (map-set ratings {job-id: job-id, rater: tx-sender}
            {
                rating: rating,
                review: review,
                timestamp: stacks-block-height
            })
        (ok true)
    )
)

;; Get rating
(define-read-only (get-rating (job-id uint) (rater principal))
    (map-get? ratings {job-id: job-id, rater: rater})
)

;; Dispute management
(define-map disputes
    uint
    {
        job-id: uint,
        initiator: principal,
        reason: (string-ascii 500),
        status: (string-ascii 20),
        timestamp: uint
    }
)

(define-data-var dispute-id-nonce uint u0)

;; Create dispute
;; #[allow(unchecked_data)]
(define-public (create-dispute (job-id uint) (reason (string-ascii 500)))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found))
         (new-dispute-id (var-get dispute-id-nonce)))
        (asserts! (is-eq (get status job) "in-progress") err-invalid-status)
        (asserts! (or (is-eq tx-sender (get poster job)) 
                      (is-eq (some tx-sender) (get assigned-to job))) err-not-authorized)
        (map-set disputes new-dispute-id
            {
                job-id: job-id,
                initiator: tx-sender,
                reason: reason,
                status: "open",
                timestamp: stacks-block-height
            })
        (var-set dispute-id-nonce (+ new-dispute-id u1))
        (ok new-dispute-id)
    )
)

;; Resolve dispute (owner only)
(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 20)))
    (let
        ((dispute (unwrap! (map-get? disputes dispute-id) err-not-found)))
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status dispute) "open") err-invalid-status)
        (map-set disputes dispute-id
            (merge dispute {status: resolution}))
        (ok true)
    )
)

;; Get dispute
(define-read-only (get-dispute (dispute-id uint))
    (map-get? disputes dispute-id)
)

;; User profile stats
(define-map user-stats
    principal
    {
        jobs-posted: uint,
        jobs-completed: uint,
        applications-made: uint,
        total-earned: uint,
        total-spent: uint
    }
)

;; Update user stats (internal helper)
(define-private (update-poster-stats (poster principal) (amount uint))
    (let
        ((stats (default-to 
            {jobs-posted: u0, jobs-completed: u0, applications-made: u0, total-earned: u0, total-spent: u0}
            (map-get? user-stats poster))))
        (map-set user-stats poster
            (merge stats {
                jobs-posted: (+ (get jobs-posted stats) u1),
                total-spent: (+ (get total-spent stats) amount)
            }))
        true
    )
)

(define-private (update-worker-stats (worker principal) (amount uint))
    (let
        ((stats (default-to 
            {jobs-posted: u0, jobs-completed: u0, applications-made: u0, total-earned: u0, total-spent: u0}
            (map-get? user-stats worker))))
        (map-set user-stats worker
            (merge stats {
                jobs-completed: (+ (get jobs-completed stats) u1),
                total-earned: (+ (get total-earned stats) amount)
            }))
        true
    )
)

;; Get user stats
(define-read-only (get-user-stats (user principal))
    (map-get? user-stats user)
)

;; Update job budget
(define-public (update-job-budget (job-id uint) (additional-budget uint))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (or (is-eq (get status job) "open") 
                      (is-eq (get status job) "in-progress")) err-invalid-status)
        (try! (stx-transfer? additional-budget tx-sender (as-contract tx-sender)))
        (map-set jobs job-id
            (merge job {budget: (+ (get budget job) additional-budget)}))
        (ok true)
    )
)

;; Update job description
(define-public (update-job-description (job-id uint) (new-description (string-ascii 500)))
    (let
        ((job (unwrap! (map-get? jobs job-id) err-not-found)))
        (asserts! (is-eq tx-sender (get poster job)) err-not-authorized)
        (asserts! (is-eq (get status job) "open") err-invalid-status)
        (map-set jobs job-id
            (merge job {description: new-description}))
        (ok true)
    )
)

;; Get application count for job
(define-read-only (get-application-count)
    (var-get application-id-nonce)
)

;; Get total jobs count
(define-read-only (get-total-jobs)
    (var-get job-id-nonce)
)

;; Emergency pause (owner only)
(define-data-var contract-paused bool false)

(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set contract-paused true)
        (ok true)
    )
)

(define-public (unpause-contract)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set contract-paused false)
        (ok true)
    )
)

(define-read-only (is-paused)
    (var-get contract-paused)
)