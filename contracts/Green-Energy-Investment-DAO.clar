(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-FUNDS (err u102))
(define-constant ERR-PROJECT-NOT-FOUND (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-VOTING-CLOSED (err u105))
(define-constant ERR-NOT-MEMBER (err u106))
(define-constant ERR-INVALID-PROJECT (err u107))

(define-constant ERR-MILESTONE-NOT-FOUND (err u109))
(define-constant ERR-MILESTONE-COMPLETED (err u110))
(define-constant ERR-INVALID-MILESTONE (err u111))
(define-constant ERR-FUNDS-ALREADY-RELEASED (err u112))

(define-constant ERR-REPUTATION-UPDATE (err u108))

(define-constant ERR-CONTRACT-PAUSED (err u113))
(define-constant ERR-CANNOT-CANCEL (err u114))


(define-data-var contract-paused bool false)

(define-data-var total-reputation-points uint u0)

(define-data-var total-members uint u0)
(define-data-var total-projects uint u0)
(define-data-var treasury-balance uint u0)

(define-map members principal uint)
(define-map member-votes { project-id: uint, member: principal } bool)
(define-map projects 
  uint 
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    funding-goal: uint,
    current-funding: uint,
    proposer: principal,
    votes-for: uint,
    votes-against: uint,
    status: (string-ascii 20),
    created-at: uint,
    voting-ends: uint,
    expected-return: uint,
    actual-return: uint
  }
)

(define-public (join-dao (stake-amount uint))
  (let ((caller tx-sender))
    (asserts! (> stake-amount u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? stake-amount caller (as-contract tx-sender)))
    (map-set members caller stake-amount)
    (var-set total-members (+ (var-get total-members) u1))
    (var-set treasury-balance (+ (var-get treasury-balance) stake-amount))
    (ok true)
  )
)

(define-public (propose-project 
  (name (string-ascii 50))
  (description (string-ascii 200))
  (funding-goal uint)
  (expected-return uint)
)
  (let ((caller tx-sender) (project-id (+ (var-get total-projects) u1)))
    (asserts! (is-some (map-get? members caller)) ERR-NOT-MEMBER)
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)
    (map-set projects project-id {
      name: name,
      description: description,
      funding-goal: funding-goal,
      current-funding: u0,
      proposer: caller,
      votes-for: u0,
      votes-against: u0,
      status: "voting",
      created-at: stacks-block-height,
      voting-ends: (+ stacks-block-height u1008),
      expected-return: expected-return,
      actual-return: u0
    })
    (var-set total-projects project-id)
    (ok project-id)
  )
)

(define-public (vote-on-project (project-id uint) (support bool))
  (let ((caller tx-sender) (member-stake (default-to u0 (map-get? members caller))))
    (asserts! (> member-stake u0) ERR-NOT-MEMBER)
    (asserts! (is-none (map-get? member-votes { project-id: project-id, member: caller })) ERR-ALREADY-VOTED)
    (match (map-get? projects project-id)
      project-data
      (begin
        (asserts! (< stacks-block-height (get voting-ends project-data)) ERR-VOTING-CLOSED)
        (map-set member-votes { project-id: project-id, member: caller } true)
        (if support
          (map-set projects project-id (merge project-data { votes-for: (+ (get votes-for project-data) member-stake) }))
          (map-set projects project-id (merge project-data { votes-against: (+ (get votes-against project-data) member-stake) }))
        )
        (ok true)
      )
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-public (fund-approved-project (project-id uint))
  (match (map-get? projects project-id)
    project-data
    (let ((votes-for (get votes-for project-data))
          (votes-against (get votes-against project-data))
          (funding-goal (get funding-goal project-data))
          (current-treasury (var-get treasury-balance)))
      (asserts! (> stacks-block-height (get voting-ends project-data)) ERR-VOTING-CLOSED)
      (asserts! (> votes-for votes-against) ERR-UNAUTHORIZED)
      (asserts! (>= current-treasury funding-goal) ERR-INSUFFICIENT-FUNDS)
      (asserts! (is-eq (get status project-data) "voting") ERR-INVALID-PROJECT)
      (try! (as-contract (stx-transfer? funding-goal tx-sender (get proposer project-data))))
      (map-set projects project-id (merge project-data { 
        status: "funded",
        current-funding: funding-goal
      }))
      (var-set treasury-balance (- current-treasury funding-goal))
      (ok true)
    )
    ERR-PROJECT-NOT-FOUND
  )
)

(define-public (report-returns (project-id uint) (actual-return uint))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (match (map-get? projects project-id)
      project-data
      (begin
        (asserts! (is-eq (get status project-data) "funded") ERR-INVALID-PROJECT)
        (map-set projects project-id (merge project-data { 
          actual-return: actual-return,
          status: "completed"
        }))
        (var-set treasury-balance (+ (var-get treasury-balance) actual-return))
        (ok true)
      )
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-public (withdraw-returns)
  (let ((caller tx-sender) 
        (member-stake (default-to u0 (map-get? members caller)))
        (total-stake (var-get treasury-balance))
        (share-ratio (/ (* member-stake u1000000) total-stake))
        (withdrawal-amount (/ (* total-stake share-ratio) u1000000)))
    (asserts! (> member-stake u0) ERR-NOT-MEMBER)
    (asserts! (> withdrawal-amount u0) ERR-INVALID-AMOUNT)
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender caller)))
    (map-delete members caller)
    (var-set total-members (- (var-get total-members) u1))
    (var-set treasury-balance (- (var-get treasury-balance) withdrawal-amount))
    (ok withdrawal-amount)
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-member-stake (member principal))
  (map-get? members member)
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-total-members)
  (var-get total-members)
)

(define-read-only (get-total-projects)
  (var-get total-projects)
)

(define-read-only (has-voted (project-id uint) (member principal))
  (is-some (map-get? member-votes { project-id: project-id, member: member }))
)


(define-map member-reputation principal {
  contribution-score: uint,
  proposal-success-rate: uint,
  total-proposals: uint,
  successful-proposals: uint,
  voting-participation: uint,
  total-votes: uint,
  last-updated: uint
})

(define-map project-impact uint {
  environmental-score: uint,
  roi-score: uint,
  community-rating: uint,
  impact-multiplier: uint
})

(define-public (update-member-reputation (member principal) (activity-type (string-ascii 20)))
  (let ((current-rep (default-to {
    contribution-score: u100,
    proposal-success-rate: u0,
    total-proposals: u0,
    successful-proposals: u0,
    voting-participation: u0,
    total-votes: u0,
    last-updated: stacks-block-height
  } (map-get? member-reputation member))))
    (begin
      (if (is-eq activity-type "vote")
        (map-set member-reputation member (merge current-rep {
          voting-participation: (+ (get voting-participation current-rep) u10),
          total-votes: (+ (get total-votes current-rep) u1),
          last-updated: stacks-block-height
        }))
        (if (is-eq activity-type "proposal")
          (map-set member-reputation member (merge current-rep {
            total-proposals: (+ (get total-proposals current-rep) u1),
            last-updated: stacks-block-height
          }))
          false
        )
      )
      (ok true)
    )
  )
)

(define-public (score-project-impact (project-id uint) (env-score uint) (roi-score uint) (community-rating uint))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (<= env-score u100) ERR-INVALID-AMOUNT)
    (asserts! (<= roi-score u100) ERR-INVALID-AMOUNT)
    (asserts! (<= community-rating u100) ERR-INVALID-AMOUNT)
    (let ((impact-multiplier (/ (+ env-score roi-score community-rating) u3)))
      (map-set project-impact project-id {
        environmental-score: env-score,
        roi-score: roi-score,
        community-rating: community-rating,
        impact-multiplier: impact-multiplier
      })
      (ok impact-multiplier)
    )
  )
)

(define-read-only (get-member-reputation (member principal))
  (map-get? member-reputation member)
)

(define-read-only (get-project-impact (project-id uint))
  (map-get? project-impact project-id)
)

(define-read-only (calculate-voting-weight (member principal))
  (let ((base-stake (default-to u0 (map-get? members member)))
        (reputation (default-to {
          contribution-score: u100,
          proposal-success-rate: u0,
          total-proposals: u0,
          successful-proposals: u0,
          voting-participation: u0,
          total-votes: u0,
          last-updated: u0
        } (map-get? member-reputation member))))
    (+ base-stake (/ (get contribution-score reputation) u10))
  )
)


(define-map project-milestones 
  { project-id: uint, milestone-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 150),
    funding-percentage: uint,
    status: (string-ascii 15),
    completed-at: (optional uint),
    funds-released: uint
  }
)

(define-map project-milestone-count uint uint)

(define-public (create-milestone 
  (project-id uint)
  (name (string-ascii 50))
  (description (string-ascii 150))
  (funding-percentage uint)
)
  (let ((caller tx-sender)
        (milestone-count (default-to u0 (map-get? project-milestone-count project-id)))
        (new-milestone-id (+ milestone-count u1)))
    (match (map-get? projects project-id)
      project-data
      (begin
        (asserts! (is-eq caller (get proposer project-data)) ERR-UNAUTHORIZED)
        (asserts! (and (<= funding-percentage u100) (> funding-percentage u0)) ERR-INVALID-AMOUNT)
        (map-set project-milestones 
          { project-id: project-id, milestone-id: new-milestone-id }
          {
            name: name,
            description: description,
            funding-percentage: funding-percentage,
            status: "pending",
            completed-at: none,
            funds-released: u0
          }
        )
        (map-set project-milestone-count project-id new-milestone-id)
        (ok new-milestone-id)
      )
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (match (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
      milestone-data
      (begin
        (asserts! (is-eq (get status milestone-data) "pending") ERR-MILESTONE-COMPLETED)
        (match (map-get? projects project-id)
          project-data
          (let ((funding-amount (/ (* (get funding-goal project-data) (get funding-percentage milestone-data)) u100)))
            (asserts! (is-eq (get status project-data) "funded") ERR-INVALID-PROJECT)
            (try! (as-contract (stx-transfer? funding-amount tx-sender (get proposer project-data))))
            (map-set project-milestones 
              { project-id: project-id, milestone-id: milestone-id }
              (merge milestone-data {
                status: "completed",
                completed-at: (some stacks-block-height),
                funds-released: funding-amount
              })
            )
            (ok funding-amount)
          )
          ERR-PROJECT-NOT-FOUND
        )
      )
      ERR-MILESTONE-NOT-FOUND
    )
  )
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-project-milestone-count (project-id uint))
  (default-to u0 (map-get? project-milestone-count project-id))
)

(define-map delegations 
  principal 
  {
    delegate-to: principal,
    delegated-at: uint,
    active: bool
  }
)

(define-map delegate-power principal uint)

(define-public (delegate-voting-power (delegate principal))
  (let (
    (caller tx-sender)
    (member-stake (default-to u0 (map-get? members caller)))
    (existing-delegation (map-get? delegations caller))
  )
    (asserts! (> member-stake u0) ERR-NOT-MEMBER)
    (asserts! (not (is-eq caller delegate)) ERR-INVALID-AMOUNT)
    (asserts! (is-some (map-get? members delegate)) ERR-NOT-MEMBER)
    (match existing-delegation
      current-del
      (if (get active current-del)
        (let ((old-delegate (get delegate-to current-del)))
          (map-set delegate-power old-delegate 
            (- (default-to u0 (map-get? delegate-power old-delegate)) member-stake))
          true
        )
        true
      )
      true
    )
    (map-set delegations caller {
      delegate-to: delegate,
      delegated-at: stacks-block-height,
      active: true
    })
    (map-set delegate-power delegate 
      (+ (default-to u0 (map-get? delegate-power delegate)) member-stake))
    (ok true)
  )
)

(define-public (revoke-delegation)
  (let (
    (caller tx-sender)
    (member-stake (default-to u0 (map-get? members caller)))
  )
    (asserts! (> member-stake u0) ERR-NOT-MEMBER)
    (match (map-get? delegations caller)
      delegation-data
      (begin
        (asserts! (get active delegation-data) ERR-INVALID-AMOUNT)
        (let ((delegate (get delegate-to delegation-data)))
          (map-set delegate-power delegate 
            (- (default-to u0 (map-get? delegate-power delegate)) member-stake))
          (map-set delegations caller (merge delegation-data { active: false }))
          (ok true)
        )
      )
      ERR-INVALID-AMOUNT
    )
  )
)

(define-read-only (get-delegation (member principal))
  (map-get? delegations member)
)

(define-read-only (get-delegated-power (delegate principal))
  (default-to u0 (map-get? delegate-power delegate))
)

(define-read-only (get-total-voting-power (member principal))
  (let (
    (own-stake (default-to u0 (map-get? members member)))
    (delegated (default-to u0 (map-get? delegate-power member)))
  )
    (+ own-stake delegated)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (var-get contract-paused) ERR-INVALID-AMOUNT)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-public (cancel-project (project-id uint))
  (let ((caller tx-sender))
    (match (map-get? projects project-id)
      project-data
      (begin
        (asserts! (is-eq caller (get proposer project-data)) ERR-UNAUTHORIZED)
        (asserts! (is-eq (get status project-data) "voting") ERR-CANNOT-CANCEL)
        (map-set projects project-id (merge project-data { 
          status: "cancelled"
        }))
        (ok true)
      )
      ERR-PROJECT-NOT-FOUND
    )
  )
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

(define-read-only (can-cancel-project (project-id uint) (caller principal))
  (match (map-get? projects project-id)
    project-data
    (and 
      (is-eq caller (get proposer project-data))
      (is-eq (get status project-data) "voting")
    )
    false
  )
)