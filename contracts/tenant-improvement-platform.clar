;; Commercial Tenant Improvement Platform
;; Manages construction projects with design coordination, permits, contractors, and completion tracking

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-STATUS (err u102))
(define-constant ERR-CONTRACTOR-NOT-FOUND (err u103))
(define-constant ERR-PERMIT-NOT-FOUND (err u104))

;; Data variables
(define-data-var project-counter uint u0)

;; Data maps
(define-map projects
    uint
    {
        location: (string-ascii 200),
        owner: principal,
        project-manager: principal,
        design-hash: (optional (string-ascii 64)),
        status: (string-ascii 20),
        start-date: uint,
        completion-date: (optional uint),
        contractor-count: uint,
        permit-count: uint
    }
)

(define-map contractors
    {project-id: uint, contractor-id: uint}
    {
        contractor-address: principal,
        trade: (string-ascii 50),
        status: (string-ascii 20),
        work-order-hash: (string-ascii 64)
    }
)

(define-map permits
    {project-id: uint, permit-id: uint}
    {
        permit-type: (string-ascii 50),
        issuing-authority: (string-ascii 100),
        permit-number: (string-ascii 50),
        approval-date: (optional uint),
        status: (string-ascii 20)
    }
)

(define-map project-contractor-counter uint uint)
(define-map project-permit-counter uint uint)

;; Public functions
(define-public (create-project (location (string-ascii 200)) (owner principal) (project-manager principal) (start-date uint))
    (let
        (
            (project-id (+ (var-get project-counter) u1))
        )
        (map-set projects project-id {
            location: location,
            owner: owner,
            project-manager: project-manager,
            design-hash: none,
            status: "planning",
            start-date: start-date,
            completion-date: none,
            contractor-count: u0,
            permit-count: u0
        })
        (var-set project-counter project-id)
        (map-set project-contractor-counter project-id u0)
        (map-set project-permit-counter project-id u0)
        (ok project-id)
    )
)

(define-public (update-design (project-id uint) (design-hash (string-ascii 64)))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        
        (map-set projects project-id (merge project {design-hash: (some design-hash)}))
        (ok true)
    )
)

(define-public (add-permit (project-id uint) (permit-type (string-ascii 50)) (issuing-authority (string-ascii 100)) (permit-number (string-ascii 50)))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
            (permit-counter (default-to u0 (map-get? project-permit-counter project-id)))
            (new-permit-id (+ permit-counter u1))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        
        (map-set permits {project-id: project-id, permit-id: new-permit-id} {
            permit-type: permit-type,
            issuing-authority: issuing-authority,
            permit-number: permit-number,
            approval-date: none,
            status: "pending"
        })
        
        (map-set project-permit-counter project-id new-permit-id)
        (map-set projects project-id (merge project {permit-count: new-permit-id}))
        (ok new-permit-id)
    )
)

(define-public (approve-permit (project-id uint) (permit-id uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
            (permit (unwrap! (map-get? permits {project-id: project-id, permit-id: permit-id}) ERR-PERMIT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        
        (map-set permits {project-id: project-id, permit-id: permit-id}
            (merge permit {
                status: "approved",
                approval-date: (some stacks-block-height)
            }))
        (ok true)
    )
)

(define-public (add-contractor (project-id uint) (contractor-address principal) (trade (string-ascii 50)) (work-order-hash (string-ascii 64)))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
            (contractor-counter (default-to u0 (map-get? project-contractor-counter project-id)))
            (new-contractor-id (+ contractor-counter u1))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        
        (map-set contractors {project-id: project-id, contractor-id: new-contractor-id} {
            contractor-address: contractor-address,
            trade: trade,
            status: "assigned",
            work-order-hash: work-order-hash
        })
        
        (map-set project-contractor-counter project-id new-contractor-id)
        (map-set projects project-id (merge project {contractor-count: new-contractor-id}))
        (ok new-contractor-id)
    )
)

(define-public (start-construction (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status project) "planning") ERR-INVALID-STATUS)
        
        (map-set projects project-id (merge project {status: "construction"}))
        (ok true)
    )
)

(define-public (complete-project (project-id uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get project-manager project)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status project) "construction") ERR-INVALID-STATUS)
        
        (map-set projects project-id (merge project {
            status: "completed",
            completion-date: (some stacks-block-height)
        }))
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-project (project-id uint))
    (map-get? projects project-id)
)

(define-read-only (get-contractor (project-id uint) (contractor-id uint))
    (map-get? contractors {project-id: project-id, contractor-id: contractor-id})
)

(define-read-only (get-permit (project-id uint) (permit-id uint))
    (map-get? permits {project-id: project-id, permit-id: permit-id})
)

(define-read-only (get-project-count)
    (var-get project-counter)
)

