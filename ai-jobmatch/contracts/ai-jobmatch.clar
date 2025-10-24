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