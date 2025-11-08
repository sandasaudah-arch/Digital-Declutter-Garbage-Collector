;; Screenshot Snowdrift Melter
;; Aggregates and archives everything named 'Screenshot (123)'
;; This contract helps manage screenshot clutter by tracking, archiving, and organizing screenshot files

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-name (err u103))
(define-constant err-invalid-size (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var total-screenshots uint u0)
(define-data-var total-archived uint u0)
(define-data-var next-screenshot-id uint u1)

;; Data Maps
(define-map screenshots
  { screenshot-id: uint }
  {
    owner: principal,
    filename: (string-ascii 256),
    file-size: uint,
    timestamp: uint,
    archived: bool,
    archive-location: (optional (string-ascii 512))
  }
)

(define-map screenshot-by-name
  { filename: (string-ascii 256), owner: principal }
  { screenshot-id: uint }
)

(define-map user-screenshot-count
  { owner: principal }
  { count: uint }
)

(define-map archived-screenshots
  { screenshot-id: uint }
  {
    archived-at: uint,
    archived-by: principal
  }
)

;; Private Functions
(define-private (is-screenshot-pattern (filename (string-ascii 256)))
  (or
    (is-some (index-of filename "S"))
    (is-some (index-of filename "s"))
  )
)

(define-private (increment-user-count (user principal))
  (let
    (
      (current-count (default-to u0 (get count (map-get? user-screenshot-count { owner: user }))))
    )
    (map-set user-screenshot-count
      { owner: user }
      { count: (+ current-count u1) }
    )
  )
)

;; Read-only Functions
(define-read-only (get-screenshot (screenshot-id uint))
  (map-get? screenshots { screenshot-id: screenshot-id })
)

(define-read-only (get-screenshot-by-name (filename (string-ascii 256)) (owner principal))
  (match (map-get? screenshot-by-name { filename: filename, owner: owner })
    entry (map-get? screenshots { screenshot-id: (get screenshot-id entry) })
    none
  )
)

(define-read-only (get-total-screenshots)
  (var-get total-screenshots)
)

(define-read-only (get-total-archived)
  (var-get total-archived)
)

(define-read-only (get-user-screenshot-count (user principal))
  (default-to u0 (get count (map-get? user-screenshot-count { owner: user })))
)

(define-read-only (is-archived (screenshot-id uint))
  (match (map-get? screenshots { screenshot-id: screenshot-id })
    screenshot (get archived screenshot)
    false
  )
)

(define-read-only (get-archive-info (screenshot-id uint))
  (map-get? archived-screenshots { screenshot-id: screenshot-id })
)

;; Public Functions
(define-public (register-screenshot (filename (string-ascii 256)) (file-size uint))
  (let
    (
      (screenshot-id (var-get next-screenshot-id))
      (caller tx-sender)
    )
    ;; Validate inputs
    (asserts! (> (len filename) u0) err-invalid-name)
    (asserts! (> file-size u0) err-invalid-size)
    (asserts! (is-screenshot-pattern filename) err-invalid-name)
    
    ;; Check if screenshot already exists
    (asserts! (is-none (map-get? screenshot-by-name { filename: filename, owner: caller })) err-already-exists)
    
    ;; Create screenshot entry
    (map-set screenshots
      { screenshot-id: screenshot-id }
      {
        owner: caller,
        filename: filename,
        file-size: file-size,
        timestamp: stacks-block-height,
        archived: false,
        archive-location: none
      }
    )
    
    ;; Create name mapping
    (map-set screenshot-by-name
      { filename: filename, owner: caller }
      { screenshot-id: screenshot-id }
    )
    
    ;; Update counters
    (var-set next-screenshot-id (+ screenshot-id u1))
    (var-set total-screenshots (+ (var-get total-screenshots) u1))
    (increment-user-count caller)
    
    (ok screenshot-id)
  )
)

(define-public (archive-screenshot (screenshot-id uint) (archive-location (string-ascii 512)))
  (let
    (
      (screenshot (unwrap! (map-get? screenshots { screenshot-id: screenshot-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner screenshot) caller) err-unauthorized)
    ;; Check if already archived
    (asserts! (not (get archived screenshot)) err-already-exists)
    
    ;; Update screenshot to archived
    (map-set screenshots
      { screenshot-id: screenshot-id }
      (merge screenshot {
        archived: true,
        archive-location: (some archive-location)
      })
    )
    
    ;; Record archive metadata
    (map-set archived-screenshots
      { screenshot-id: screenshot-id }
      {
        archived-at: stacks-block-height,
        archived-by: caller
      }
    )
    
    ;; Update archived count
    (var-set total-archived (+ (var-get total-archived) u1))
    
    (ok true)
  )
)

(define-public (bulk-archive-screenshots (screenshot-ids (list 50 uint)) (archive-location (string-ascii 512)))
  (ok (map archive-single-screenshot screenshot-ids))
)

(define-private (archive-single-screenshot (screenshot-id uint))
  (match (map-get? screenshots { screenshot-id: screenshot-id })
    screenshot
      (if (and (is-eq (get owner screenshot) tx-sender) (not (get archived screenshot)))
        (begin
          (map-set screenshots
            { screenshot-id: screenshot-id }
            (merge screenshot {
              archived: true,
              archive-location: (some "bulk-archive")
            })
          )
          (map-set archived-screenshots
            { screenshot-id: screenshot-id }
            {
              archived-at: stacks-block-height,
              archived-by: tx-sender
            }
          )
          (var-set total-archived (+ (var-get total-archived) u1))
          true
        )
        false
      )
    false
  )
)

(define-public (update-screenshot-name (screenshot-id uint) (new-filename (string-ascii 256)))
  (let
    (
      (screenshot (unwrap! (map-get? screenshots { screenshot-id: screenshot-id }) err-not-found))
      (caller tx-sender)
      (old-filename (get filename screenshot))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner screenshot) caller) err-unauthorized)
    (asserts! (> (len new-filename) u0) err-invalid-name)
    
    ;; Remove old name mapping
    (map-delete screenshot-by-name { filename: old-filename, owner: caller })
    
    ;; Update screenshot
    (map-set screenshots
      { screenshot-id: screenshot-id }
      (merge screenshot { filename: new-filename })
    )
    
    ;; Create new name mapping
    (map-set screenshot-by-name
      { filename: new-filename, owner: caller }
      { screenshot-id: screenshot-id }
    )
    
    (ok true)
  )
)

(define-public (delete-screenshot (screenshot-id uint))
  (let
    (
      (screenshot (unwrap! (map-get? screenshots { screenshot-id: screenshot-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner screenshot) caller) err-unauthorized)
    
    ;; Delete mappings
    (map-delete screenshots { screenshot-id: screenshot-id })
    (map-delete screenshot-by-name { filename: (get filename screenshot), owner: caller })
    
    ;; Update counters
    (var-set total-screenshots (- (var-get total-screenshots) u1))
    (if (get archived screenshot)
      (var-set total-archived (- (var-get total-archived) u1))
      true
    )
    
    (ok true)
  )
)

;; title: screenshot-snowdrift-melter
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

