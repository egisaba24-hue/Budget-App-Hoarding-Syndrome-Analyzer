;; side-hustle-graveyard-memorial-service
;; Documents the lifecycle from 'passive income dreams' to 'unused domain names'

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-INVALID-INPUT (err u202))
(define-constant ERR-ALREADY-EXISTS (err u203))
(define-constant ERR-UNAUTHORIZED (err u204))
(define-constant ENTHUSIASM-DECAY-RATE u10) ;; Enthusiasm decreases by 10% per milestone missed
(define-constant MAX-SIDE-HUSTLES u100)
(define-constant GRAVEYARD-THRESHOLD u30) ;; Days of inactivity before memorial

;; Data Variables
(define-data-var next-venture-id uint u1)
(define-data-var total-ventures uint u0)
(define-data-var total-abandoned uint u0)
(define-data-var total-successful uint u0)
(define-data-var memorial-count uint u0)

;; Data Maps
(define-map side-ventures
    { venture-id: uint }
    {
        owner: principal,
        name: (string-ascii 100),
        description: (string-ascii 200),
        category: (string-ascii 50),
        initial-enthusiasm: uint,
        current-enthusiasm: uint,
        creation-date: uint,
        last-activity: uint,
        status: (string-ascii 20),
        milestones-planned: uint,
        milestones-achieved: uint,
        domain-purchased: bool,
        social-media-created: bool,
        logo-designed: bool,
        business-plan-written: bool,
        first-customer: bool,
        revenue-generated: uint,
        abandonment-reason: (string-ascii 200)
    }
)

(define-map user-venture-history
    { user: principal }
    {
        total-ventures: uint,
        active-ventures: uint,
        abandoned-ventures: uint,
        successful-ventures: uint,
        average-lifespan: uint,
        most-common-abandonment-stage: (string-ascii 50),
        total-domains-purchased: uint,
        total-revenue-generated: uint,
        enthusiasm-consistency-score: uint
    }
)

(define-map venture-categories
    { category: (string-ascii 50) }
    {
        total-ventures: uint,
        success-rate: uint,
        average-lifespan: uint,
        common-abandonment-reasons: (list 5 (string-ascii 100))
    }
)

(define-map memorial-services
    { venture-id: uint }
    {
        memorial-date: uint,
        eulogy: (string-ascii 500),
        lessons-learned: (string-ascii 300),
        assets-left-behind: (list 10 (string-ascii 100)),
        mourners: (list 20 principal),
        memorial-type: (string-ascii 50)
    }
)

;; Private Functions
(define-private (calculate-enthusiasm-decay (days-inactive uint) (initial-enthusiasm uint))
    (let (
        (decay-factor (/ (* days-inactive ENTHUSIASM-DECAY-RATE) u100))
        (remaining-enthusiasm (if (> initial-enthusiasm decay-factor)
                                (- initial-enthusiasm decay-factor)
                                u0))
    )
    remaining-enthusiasm
    )
)

(define-private (update-user-history (user principal) (venture-data (tuple (owner principal) (name (string-ascii 100)) (description (string-ascii 200)) (category (string-ascii 50)) (initial-enthusiasm uint) (current-enthusiasm uint) (creation-date uint) (last-activity uint) (status (string-ascii 20)) (milestones-planned uint) (milestones-achieved uint) (domain-purchased bool) (social-media-created bool) (logo-designed bool) (business-plan-written bool) (first-customer bool) (revenue-generated uint) (abandonment-reason (string-ascii 200)))))
    (let (
        (current-history (default-to 
            {
                total-ventures: u0,
                active-ventures: u0,
                abandoned-ventures: u0,
                successful-ventures: u0,
                average-lifespan: u0,
                most-common-abandonment-stage: "planning",
                total-domains-purchased: u0,
                total-revenue-generated: u0,
                enthusiasm-consistency-score: u100
            }
            (map-get? user-venture-history { user: user })
        ))
        (is-abandoned (is-eq (get status venture-data) "abandoned"))
        (is-successful (is-eq (get status venture-data) "successful"))
        (domain-count (if (get domain-purchased venture-data) u1 u0))
    )
    (map-set user-venture-history { user: user }
        (merge current-history {
            total-ventures: (+ (get total-ventures current-history) u1),
            abandoned-ventures: (if is-abandoned 
                                 (+ (get abandoned-ventures current-history) u1)
                                 (get abandoned-ventures current-history)),
            successful-ventures: (if is-successful
                                 (+ (get successful-ventures current-history) u1)
                                 (get successful-ventures current-history)),
            total-domains-purchased: (+ (get total-domains-purchased current-history) domain-count),
            total-revenue-generated: (+ (get total-revenue-generated current-history) (get revenue-generated venture-data))
        })
    )
    )
)

(define-private (calculate-venture-lifespan (creation-date uint) (last-activity uint))
    (if (> last-activity creation-date)
        (- last-activity creation-date)
        u0
    )
)

(define-private (determine-abandonment-stage (milestones-achieved uint) (domain-purchased bool) (social-media-created bool) (logo-designed bool) (business-plan-written bool) (first-customer bool))
    (if first-customer
        "customer-acquisition"
        (if business-plan-written
            "execution"
            (if (or logo-designed social-media-created)
                "branding"
                (if domain-purchased
                    "domain-hoarding"
                    "dreaming"
                )
            )
        )
    )
)

;; Public Functions
(define-public (register-side-venture (name (string-ascii 100)) (description (string-ascii 200)) (category (string-ascii 50)) (initial-enthusiasm uint) (milestones-planned uint))
    (let (
        (venture-id (var-get next-venture-id))
    )
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (<= initial-enthusiasm u100) ERR-INVALID-INPUT)
    (asserts! (> milestones-planned u0) ERR-INVALID-INPUT)
    
    ;; Create the venture record
    (map-set side-ventures { venture-id: venture-id }
        {
            owner: tx-sender,
            name: name,
            description: description,
            category: category,
            initial-enthusiasm: initial-enthusiasm,
            current-enthusiasm: initial-enthusiasm,
            creation-date: stacks-block-height,
            last-activity: stacks-block-height,
            status: "active",
            milestones-planned: milestones-planned,
            milestones-achieved: u0,
            domain-purchased: false,
            social-media-created: false,
            logo-designed: false,
            business-plan-written: false,
            first-customer: false,
            revenue-generated: u0,
            abandonment-reason: ""
        }
    )
    
    ;; Update counters
    (var-set next-venture-id (+ venture-id u1))
    (var-set total-ventures (+ (var-get total-ventures) u1))
    
    (ok venture-id)
    )
)

(define-public (update-venture-progress (venture-id uint) (milestone-achieved bool) (domain-purchased bool) (social-media-created bool) (logo-designed bool) (business-plan-written bool) (first-customer bool) (revenue-amount uint))
    (match (map-get? side-ventures { venture-id: venture-id })
        venture-data (begin
            (asserts! (is-eq (get owner venture-data) tx-sender) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status venture-data) "active") ERR-INVALID-INPUT)
            
            (let (
                (new-milestones (if milestone-achieved 
                                  (+ (get milestones-achieved venture-data) u1)
                                  (get milestones-achieved venture-data)))
                (days-since-creation (- stacks-block-height (get creation-date venture-data)))
                (current-enthusiasm (calculate-enthusiasm-decay days-since-creation (get initial-enthusiasm venture-data)))
            )
            
            (map-set side-ventures { venture-id: venture-id }
                (merge venture-data {
                    milestones-achieved: new-milestones,
                    domain-purchased: (or (get domain-purchased venture-data) domain-purchased),
                    social-media-created: (or (get social-media-created venture-data) social-media-created),
                    logo-designed: (or (get logo-designed venture-data) logo-designed),
                    business-plan-written: (or (get business-plan-written venture-data) business-plan-written),
                    first-customer: (or (get first-customer venture-data) first-customer),
                    revenue-generated: (+ (get revenue-generated venture-data) revenue-amount),
                    current-enthusiasm: current-enthusiasm,
                    last-activity: stacks-block-height
                })
            )
            
            (ok true)
            )
        )
        ERR-NOT-FOUND
    )
)

(define-public (abandon-venture (venture-id uint) (reason (string-ascii 200)))
    (match (map-get? side-ventures { venture-id: venture-id })
        venture-data (begin
            (asserts! (is-eq (get owner venture-data) tx-sender) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status venture-data) "active") ERR-INVALID-INPUT)
            
            (let (
                (updated-venture (merge venture-data {
                    status: "abandoned",
                    abandonment-reason: reason,
                    last-activity: stacks-block-height
                }))
            )
            
            (map-set side-ventures { venture-id: venture-id } updated-venture)
            (update-user-history tx-sender updated-venture)
            
            ;; Update global counters
            (var-set total-abandoned (+ (var-get total-abandoned) u1))
            
            (ok true)
            )
        )
        ERR-NOT-FOUND
    )
)

(define-public (hold-memorial-service (venture-id uint) (eulogy (string-ascii 500)) (lessons-learned (string-ascii 300)) (assets (list 10 (string-ascii 100))))
    (match (map-get? side-ventures { venture-id: venture-id })
        venture-data (begin
            (asserts! (is-eq (get owner venture-data) tx-sender) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status venture-data) "abandoned") ERR-INVALID-INPUT)
            
            (map-set memorial-services { venture-id: venture-id }
                {
                    memorial-date: stacks-block-height,
                    eulogy: eulogy,
                    lessons-learned: lessons-learned,
                    assets-left-behind: assets,
                    mourners: (list tx-sender),
                    memorial-type: "digital-graveyard"
                }
            )
            
            (var-set memorial-count (+ (var-get memorial-count) u1))
            
            (ok true)
        )
        ERR-NOT-FOUND
    )
)

(define-public (attend-memorial (venture-id uint))
    (match (map-get? memorial-services { venture-id: venture-id })
        memorial-data (let (
            (current-mourners (get mourners memorial-data))
        )
        (if (< (len current-mourners) u20)
            (begin
                (map-set memorial-services { venture-id: venture-id }
                    (merge memorial-data {
                        mourners: (unwrap! (as-max-len? (append current-mourners tx-sender) u20) ERR-INVALID-INPUT)
                    })
                )
                (ok true)
            )
            (ok false) ;; Memorial is full
        )
        )
        ERR-NOT-FOUND
    )
)

;; Read-only functions
(define-read-only (get-venture (venture-id uint))
    (map-get? side-ventures { venture-id: venture-id })
)

(define-read-only (get-user-history (user principal))
    (map-get? user-venture-history { user: user })
)

(define-read-only (get-memorial-service (venture-id uint))
    (map-get? memorial-services { venture-id: venture-id })
)

(define-read-only (get-abandonment-statistics)
    {
        total-ventures: (var-get total-ventures),
        total-abandoned: (var-get total-abandoned),
        total-successful: (var-get total-successful),
        abandonment-rate: (if (> (var-get total-ventures) u0)
                            (/ (* (var-get total-abandoned) u100) (var-get total-ventures))
                            u0),
        memorial-count: (var-get memorial-count)
    }
)

(define-read-only (calculate-venture-health (venture-id uint))
    (match (map-get? side-ventures { venture-id: venture-id })
        venture-data (let (
            (progress-ratio (if (> (get milestones-planned venture-data) u0)
                              (/ (* (get milestones-achieved venture-data) u100) (get milestones-planned venture-data))
                              u0))
            (enthusiasm-level (get current-enthusiasm venture-data))
            (activity-score (if (< (- stacks-block-height (get last-activity venture-data)) GRAVEYARD-THRESHOLD)
                              u100
                              u0))
        )
        (some (/ (+ progress-ratio enthusiasm-level activity-score) u3))
        )
        none
    )
)

(define-read-only (is-venture-dead (venture-id uint))
    (match (map-get? side-ventures { venture-id: venture-id })
        venture-data (let (
            (days-inactive (- stacks-block-height (get last-activity venture-data)))
        )
        (some (>= days-inactive GRAVEYARD-THRESHOLD))
        )
        none
    )
)

