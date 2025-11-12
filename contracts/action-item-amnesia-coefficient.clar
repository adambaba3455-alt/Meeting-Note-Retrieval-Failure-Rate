;; title: action-item-amnesia-coefficient
;; version: 1.0.0
;; summary: Quantifies action item recall effectiveness and completion rates
;; description: Tracks action items from meetings and calculates amnesia coefficients
;;              based on completion rates, time-to-recall, and follow-up effectiveness.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ITEM-NOT-FOUND (err u201))
(define-constant ERR-ITEM-ALREADY-COMPLETED (err u202))
(define-constant ERR-INVALID-PARAMETERS (err u203))
(define-constant ERR-INVALID-PRIORITY (err u204))
(define-constant ERR-ITEM-EXPIRED (err u205))
(define-constant ERR-NO-ITEMS (err u206))

;; Priority levels
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-URGENT u4)

;; Data Variables
(define-data-var item-id-nonce uint u0)
(define-data-var total-items-created uint u0)
(define-data-var total-items-completed uint u0)
(define-data-var total-items-forgotten uint u0)

;; Data Maps

;; Action item details
(define-map action-items
  { item-id: uint }
  {
    owner: principal,
    description: (string-utf8 256),
    priority: uint,
    created-at: uint,
    due-by: uint,
    completed-at: uint,
    is-completed: bool,
    is-forgotten: bool,
    recall-time: uint,
    context-preserved: bool
  }
)

;; User action item statistics
(define-map user-action-stats
  { user: principal }
  {
    total-created: uint,
    total-completed: uint,
    total-forgotten: uint,
    total-overdue: uint,
    amnesia-coefficient: uint,
    avg-completion-time: uint,
    last-updated: uint
  }
)

;; User's active items list
(define-map user-active-items
  { user: principal, item-id: uint }
  { is-active: bool }
)

;; Meeting context for action items
(define-map meeting-context
  { meeting-id: uint }
  {
    organizer: principal,
    created-at: uint,
    item-count: uint,
    description: (string-utf8 128)
  }
)

;; Link items to meetings
(define-map item-meeting-link
  { item-id: uint }
  { meeting-id: uint }
)

;; Public Functions

;; Create a new action item
(define-public (create-action-item (description (string-utf8 256)) (priority uint) (due-blocks uint))
  (let
    (
      (item-id (+ (var-get item-id-nonce) u1))
      (caller tx-sender)
      (due-at (+ stacks-block-height due-blocks))
    )
    (asserts! (> (len description) u0) ERR-INVALID-PARAMETERS)
    (asserts! (and (>= priority PRIORITY-LOW) (<= priority PRIORITY-URGENT)) ERR-INVALID-PRIORITY)
    (asserts! (> due-blocks u0) ERR-INVALID-PARAMETERS)
    
    ;; Create action item
    (map-set action-items
      { item-id: item-id }
      {
        owner: caller,
        description: description,
        priority: priority,
        created-at: stacks-block-height,
        due-by: due-at,
        completed-at: u0,
        is-completed: false,
        is-forgotten: false,
        recall-time: u0,
        context-preserved: true
      }
    )
    
    ;; Add to user's active items
    (map-set user-active-items
      { user: caller, item-id: item-id }
      { is-active: true }
    )
    
    ;; Update user statistics
    (match (map-get? user-action-stats { user: caller })
      stats (map-set user-action-stats
              { user: caller }
              (merge stats {
                total-created: (+ (get total-created stats) u1),
                last-updated: stacks-block-height
              })
            )
      (map-set user-action-stats
        { user: caller }
        {
          total-created: u1,
          total-completed: u0,
          total-forgotten: u0,
          total-overdue: u0,
          amnesia-coefficient: u0,
          avg-completion-time: u0,
          last-updated: stacks-block-height
        }
      )
    )
    
    (var-set item-id-nonce item-id)
    (var-set total-items-created (+ (var-get total-items-created) u1))
    (ok item-id)
  )
)

;; Mark an action item as completed
(define-public (complete-action-item (item-id uint) (context-preserved bool))
  (let
    (
      (caller tx-sender)
      (item (unwrap! (map-get? action-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
      (completion-time (- stacks-block-height (get created-at item)))
    )
    (asserts! (is-eq (get owner item) caller) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed item)) ERR-ITEM-ALREADY-COMPLETED)
    
    ;; Update item
    (map-set action-items
      { item-id: item-id }
      (merge item {
        completed-at: stacks-block-height,
        is-completed: true,
        recall-time: completion-time,
        context-preserved: context-preserved
      })
    )
    
    ;; Deactivate from user's active list
    (map-set user-active-items
      { user: caller, item-id: item-id }
      { is-active: false }
    )
    
    ;; Update user statistics
    (unwrap! (match (map-get? user-action-stats { user: caller })
      stats (ok (let
              (
                (new-completed (+ (get total-completed stats) u1))
                (new-avg (/ (+ (* (get avg-completion-time stats) (get total-completed stats))
                              completion-time)
                           new-completed))
              )
              (map-set user-action-stats
                { user: caller }
                (merge stats {
                  total-completed: new-completed,
                  avg-completion-time: new-avg,
                  last-updated: stacks-block-height
                })
              )
            ))
      ERR-INVALID-PARAMETERS
    ) ERR-INVALID-PARAMETERS)
    
    (var-set total-items-completed (+ (var-get total-items-completed) u1))
    (ok true)
  )
)

;; Mark an action item as forgotten
(define-public (mark-as-forgotten (item-id uint))
  (let
    (
      (caller tx-sender)
      (item (unwrap! (map-get? action-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
    )
    (asserts! (is-eq (get owner item) caller) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed item)) ERR-ITEM-ALREADY-COMPLETED)
    
    ;; Update item
    (map-set action-items
      { item-id: item-id }
      (merge item {
        is-forgotten: true,
        context-preserved: false
      })
    )
    
    ;; Update user statistics
    (unwrap! (match (map-get? user-action-stats { user: caller })
      stats (ok (map-set user-action-stats
              { user: caller }
              (merge stats {
                total-forgotten: (+ (get total-forgotten stats) u1),
                last-updated: stacks-block-height
              })
            ))
      ERR-INVALID-PARAMETERS
    ) ERR-INVALID-PARAMETERS)
    
    (var-set total-items-forgotten (+ (var-get total-items-forgotten) u1))
    (ok true)
  )
)

;; Update action item priority
(define-public (update-priority (item-id uint) (new-priority uint))
  (let
    (
      (caller tx-sender)
      (item (unwrap! (map-get? action-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
    )
    (asserts! (is-eq (get owner item) caller) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed item)) ERR-ITEM-ALREADY-COMPLETED)
    (asserts! (and (>= new-priority PRIORITY-LOW) (<= new-priority PRIORITY-URGENT)) ERR-INVALID-PRIORITY)
    
    (map-set action-items
      { item-id: item-id }
      (merge item { priority: new-priority })
    )
    (ok true)
  )
)

;; Calculate amnesia coefficient for user
(define-public (calculate-amnesia-coefficient)
  (let
    (
      (caller tx-sender)
      (stats (unwrap! (map-get? user-action-stats { user: caller }) ERR-INVALID-PARAMETERS))
      (total-created (get total-created stats))
      (total-forgotten (get total-forgotten stats))
      (total-completed (get total-completed stats))
    )
    (asserts! (> total-created u0) ERR-NO-ITEMS)
    
    ;; Amnesia coefficient: (forgotten * 10000) / (created + forgotten - completed)
    ;; Higher score = higher amnesia rate
    (let
      (
        (active-and-forgotten (+ (- total-created total-completed) total-forgotten))
        (coefficient (if (> active-and-forgotten u0)
                       (/ (* total-forgotten u10000) active-and-forgotten)
                       u0))
      )
      (map-set user-action-stats
        { user: caller }
        (merge stats {
          amnesia-coefficient: coefficient,
          last-updated: stacks-block-height
        })
      )
      (ok coefficient)
    )
  )
)

;; Check and mark overdue items
(define-public (check-overdue-item (item-id uint))
  (let
    (
      (caller tx-sender)
      (item (unwrap! (map-get? action-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
    )
    (asserts! (is-eq (get owner item) caller) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed item)) ERR-ITEM-ALREADY-COMPLETED)
    
    (if (>= stacks-block-height (get due-by item))
      (begin
        ;; Update user statistics for overdue
        (match (map-get? user-action-stats { user: caller })
          stats (map-set user-action-stats
                  { user: caller }
                  (merge stats {
                    total-overdue: (+ (get total-overdue stats) u1),
                    last-updated: stacks-block-height
                  })
                )
          false
        )
        (ok true)
      )
      (ok false)
    )
  )
)

;; Read-only Functions

;; Get action item details
(define-read-only (get-action-item (item-id uint))
  (map-get? action-items { item-id: item-id })
)

;; Get user action statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-action-stats { user: user })
)

;; Check if item is active for user
(define-read-only (is-item-active (user principal) (item-id uint))
  (default-to false
    (get is-active (map-get? user-active-items { user: user, item-id: item-id }))
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  {
    total-created: (var-get total-items-created),
    total-completed: (var-get total-items-completed),
    total-forgotten: (var-get total-items-forgotten)
  }
)

;; Calculate completion rate for a user (percentage * 100)
(define-read-only (get-completion-rate (user principal))
  (match (map-get? user-action-stats { user: user })
    stats (let
            (
              (created (get total-created stats))
              (completed (get total-completed stats))
            )
            (if (> created u0)
              (ok (/ (* completed u10000) created))
              (ok u0)
            )
          )
    ERR-INVALID-PARAMETERS
  )
)

;; Get amnesia coefficient for a user
(define-read-only (get-amnesia-coefficient (user principal))
  (match (map-get? user-action-stats { user: user })
    stats (ok (get amnesia-coefficient stats))
    (ok u0)
  )
)

;; Check if item is overdue
(define-read-only (is-overdue (item-id uint))
  (match (map-get? action-items { item-id: item-id })
    item (ok (and (not (get is-completed item))
                 (>= stacks-block-height (get due-by item))))
    ERR-ITEM-NOT-FOUND
  )
)

;; Get average completion time for user
(define-read-only (get-avg-completion-time (user principal))
  (match (map-get? user-action-stats { user: user })
    stats (ok (get avg-completion-time stats))
    (ok u0)
  )
)

;; Private Functions
(define-private (min (a uint) (b uint))
  (if (< a b) a b)
)

