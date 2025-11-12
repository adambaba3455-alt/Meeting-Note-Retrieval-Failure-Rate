;; title: notebook-scattering-entropy
;; version: 1.0.0
;; summary: Tracks and calculates entropy of note distribution across storage mediums
;; description: Models the distribution of notes across various devices and storage locations,
;;              calculating entropy scores to measure scattering and retrieval difficulty.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-LOCATION (err u101))
(define-constant ERR-LOCATION-EXISTS (err u102))
(define-constant ERR-LOCATION-NOT-FOUND (err u103))
(define-constant ERR-INVALID-PARAMETERS (err u104))
(define-constant ERR-OVERFLOW (err u105))
(define-constant ERR-NO-NOTES (err u106))

;; Data Variables
(define-data-var location-id-nonce uint u0)
(define-data-var global-note-count uint u0)
(define-data-var total-retrievals uint u0)
(define-data-var failed-retrievals uint u0)

;; Data Maps
;; Storage location details
(define-map storage-locations
  { location-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    storage-type: (string-ascii 32),
    note-count: uint,
    last-accessed: uint,
    created-at: uint,
    is-active: bool
  }
)

;; User's storage location list
(define-map user-locations
  { user: principal, location-id: uint }
  { exists: bool }
)

;; User statistics
(define-map user-stats
  { user: principal }
  {
    total-locations: uint,
    total-notes: uint,
    entropy-score: uint,
    retrieval-attempts: uint,
    failed-retrievals: uint,
    last-updated: uint
  }
)

;; Note tracking
(define-map notes
  { note-id: uint }
  {
    owner: principal,
    location-id: uint,
    created-at: uint,
    retrieved-count: uint,
    last-retrieved: uint
  }
)

;; User note count
(define-map user-note-count
  { user: principal }
  { count: uint }
)

;; Public Functions

;; Register a new storage location
(define-public (register-storage-location (name (string-ascii 64)) (storage-type (string-ascii 32)))
  (let
    (
      (location-id (+ (var-get location-id-nonce) u1))
      (caller tx-sender)
    )
    (asserts! (> (len name) u0) ERR-INVALID-PARAMETERS)
    (asserts! (> (len storage-type) u0) ERR-INVALID-PARAMETERS)
    
    ;; Create storage location
    (map-set storage-locations
      { location-id: location-id }
      {
        owner: caller,
        name: name,
        storage-type: storage-type,
        note-count: u0,
        last-accessed: stacks-block-height,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Add to user's location list
    (map-set user-locations
      { user: caller, location-id: location-id }
      { exists: true }
    )
    
    ;; Update user stats
    (match (map-get? user-stats { user: caller })
      stats (map-set user-stats
              { user: caller }
              (merge stats { 
                total-locations: (+ (get total-locations stats) u1),
                last-updated: stacks-block-height
              })
            )
      (map-set user-stats
        { user: caller }
        {
          total-locations: u1,
          total-notes: u0,
          entropy-score: u0,
          retrieval-attempts: u0,
          failed-retrievals: u0,
          last-updated: stacks-block-height
        }
      )
    )
    
    ;; Increment nonce
    (var-set location-id-nonce location-id)
    (ok location-id)
  )
)

;; Add a note to a storage location
(define-public (add-note (location-id uint))
  (let
    (
      (caller tx-sender)
      (location (unwrap! (map-get? storage-locations { location-id: location-id }) ERR-LOCATION-NOT-FOUND))
      (note-id (+ (var-get global-note-count) u1))
    )
    (asserts! (is-eq (get owner location) caller) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active location) ERR-INVALID-LOCATION)
    
    ;; Update location note count
    (map-set storage-locations
      { location-id: location-id }
      (merge location {
        note-count: (+ (get note-count location) u1),
        last-accessed: stacks-block-height
      })
    )
    
    ;; Create note entry
    (map-set notes
      { note-id: note-id }
      {
        owner: caller,
        location-id: location-id,
        created-at: stacks-block-height,
        retrieved-count: u0,
        last-retrieved: u0
      }
    )
    
    ;; Update user note count
    (match (map-get? user-note-count { user: caller })
      existing (map-set user-note-count
                 { user: caller }
                 { count: (+ (get count existing) u1) }
               )
      (map-set user-note-count { user: caller } { count: u1 })
    )
    
    ;; Update user stats
    (match (map-get? user-stats { user: caller })
      stats (map-set user-stats
              { user: caller }
              (merge stats {
                total-notes: (+ (get total-notes stats) u1),
                last-updated: stacks-block-height
              })
            )
      (map-set user-stats { user: caller } {
        total-locations: u0,
        total-notes: u1,
        entropy-score: u0,
        retrieval-attempts: u0,
        failed-retrievals: u0,
        last-updated: stacks-block-height
      })
    )
    
    (var-set global-note-count note-id)
    (ok note-id)
  )
)

;; Record a retrieval attempt
(define-public (record-retrieval (note-id uint) (success bool))
  (let
    (
      (caller tx-sender)
      (note (unwrap! (map-get? notes { note-id: note-id }) ERR-INVALID-PARAMETERS))
    )
    (asserts! (is-eq (get owner note) caller) ERR-NOT-AUTHORIZED)
    
    ;; Update note retrieval stats
    (if success
      (map-set notes
        { note-id: note-id }
        (merge note {
          retrieved-count: (+ (get retrieved-count note) u1),
          last-retrieved: stacks-block-height
        })
      )
      (var-set failed-retrievals (+ (var-get failed-retrievals) u1))
    )
    
    ;; Update user stats
    (unwrap! (match (map-get? user-stats { user: caller })
      stats (ok (map-set user-stats
              { user: caller }
              (merge stats {
                retrieval-attempts: (+ (get retrieval-attempts stats) u1),
                failed-retrievals: (if success 
                                     (get failed-retrievals stats)
                                     (+ (get failed-retrievals stats) u1)),
                last-updated: stacks-block-height
              })
            ))
      ERR-INVALID-PARAMETERS
    ) ERR-INVALID-PARAMETERS)
    
    (var-set total-retrievals (+ (var-get total-retrievals) u1))
    (ok success)
  )
)

;; Calculate and update entropy score for a user
(define-public (calculate-entropy-score)
  (let
    (
      (caller tx-sender)
      (stats (unwrap! (map-get? user-stats { user: caller }) ERR-INVALID-PARAMETERS))
      (total-locations (get total-locations stats))
      (total-notes (get total-notes stats))
    )
    (asserts! (> total-locations u0) ERR-INVALID-LOCATION)
    (asserts! (> total-notes u0) ERR-NO-NOTES)
    
    ;; Simple entropy calculation: (locations * 100) / sqrt(notes)
    ;; Higher score = more scattered notes
    (let
      (
        (entropy (/ (* total-locations u100) (max u1 total-notes)))
      )
      (map-set user-stats
        { user: caller }
        (merge stats {
          entropy-score: entropy,
          last-updated: stacks-block-height
        })
      )
      (ok entropy)
    )
  )
)

;; Deactivate a storage location
(define-public (deactivate-location (location-id uint))
  (let
    (
      (caller tx-sender)
      (location (unwrap! (map-get? storage-locations { location-id: location-id }) ERR-LOCATION-NOT-FOUND))
    )
    (asserts! (is-eq (get owner location) caller) ERR-NOT-AUTHORIZED)
    
    (map-set storage-locations
      { location-id: location-id }
      (merge location { is-active: false })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get storage location details
(define-read-only (get-location (location-id uint))
  (map-get? storage-locations { location-id: location-id })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Get note details
(define-read-only (get-note (note-id uint))
  (map-get? notes { note-id: note-id })
)

;; Get user's total note count
(define-read-only (get-user-note-count (user principal))
  (default-to { count: u0 } (map-get? user-note-count { user: user }))
)

;; Get global retrieval statistics
(define-read-only (get-global-stats)
  {
    total-notes: (var-get global-note-count),
    total-retrievals: (var-get total-retrievals),
    failed-retrievals: (var-get failed-retrievals)
  }
)

;; Calculate retrieval failure rate for a user (percentage * 100)
(define-read-only (get-failure-rate (user principal))
  (match (map-get? user-stats { user: user })
    stats (let
            (
              (attempts (get retrieval-attempts stats))
              (failures (get failed-retrievals stats))
            )
            (if (> attempts u0)
              (ok (/ (* failures u10000) attempts))
              (ok u0)
            )
          )
    ERR-INVALID-PARAMETERS
  )
)

;; Get entropy score for a user
(define-read-only (get-entropy-score (user principal))
  (match (map-get? user-stats { user: user })
    stats (ok (get entropy-score stats))
    (ok u0)
  )
)

;; Check if user owns a location
(define-read-only (user-owns-location (user principal) (location-id uint))
  (default-to false
    (get exists (map-get? user-locations { user: user, location-id: location-id }))
  )
)

;; Private Functions
(define-private (max (a uint) (b uint))
  (if (> a b) a b)
)

