;; Temp-to-Tidy Transmogrifier
;; Promotes 'final_final_v7' into something you can admit to
;; This contract manages temporary file naming conventions and promotes them to organized names

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-name (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-already-promoted (err u305))
(define-constant err-invalid-version (err u306))

;; Data Variables
(define-data-var total-temp-files uint u0)
(define-data-var total-promoted uint u0)
(define-data-var next-file-id uint u1)

;; Data Maps
(define-map temp-files
  { file-id: uint }
  {
    owner: principal,
    temp-name: (string-ascii 256),
    tidy-name: (optional (string-ascii 256)),
    version: uint,
    registered-at: uint,
    promoted: bool,
    promoted-at: (optional uint)
  }
)

(define-map temp-name-registry
  { temp-name: (string-ascii 256), owner: principal }
  { file-id: uint }
)

(define-map tidy-name-registry
  { tidy-name: (string-ascii 256), owner: principal }
  { file-id: uint }
)

(define-map user-file-stats
  { owner: principal }
  {
    temp-count: uint,
    promoted-count: uint
  }
)

(define-map version-chain
  { base-name: (string-ascii 128), owner: principal }
  {
    latest-version: uint,
    file-ids: (list 20 uint)
  }
)

(define-map naming-patterns
  { pattern-id: uint }
  {
    pattern: (string-ascii 64),
    occurrences: uint
  }
)

;; Private Functions
(define-private (is-temp-pattern (filename (string-ascii 256)))
  (or
    (or
      (is-some (index-of filename "f"))
      (is-some (index-of filename "t"))
    )
    (or
      (is-some (index-of filename "d"))
      (or
        (is-some (index-of filename "v"))
        (is-some (index-of filename "c"))
      )
    )
  )
)

(define-private (extract-version (filename (string-ascii 256)))
  ;; Simple version extraction - returns u1 as default
  u1
)

(define-private (increment-user-stats (user principal) (is-promotion bool))
  (let
    (
      (current-stats (default-to { temp-count: u0, promoted-count: u0 } (map-get? user-file-stats { owner: user })))
    )
    (if is-promotion
      (map-set user-file-stats
        { owner: user }
        {
          temp-count: (get temp-count current-stats),
          promoted-count: (+ (get promoted-count current-stats) u1)
        }
      )
      (map-set user-file-stats
        { owner: user }
        {
          temp-count: (+ (get temp-count current-stats) u1),
          promoted-count: (get promoted-count current-stats)
        }
      )
    )
  )
)

;; Read-only Functions
(define-read-only (get-temp-file (file-id uint))
  (map-get? temp-files { file-id: file-id })
)

(define-read-only (get-file-by-temp-name (temp-name (string-ascii 256)) (owner principal))
  (match (map-get? temp-name-registry { temp-name: temp-name, owner: owner })
    entry (map-get? temp-files { file-id: (get file-id entry) })
    none
  )
)

(define-read-only (get-file-by-tidy-name (tidy-name (string-ascii 256)) (owner principal))
  (match (map-get? tidy-name-registry { tidy-name: tidy-name, owner: owner })
    entry (map-get? temp-files { file-id: (get file-id entry) })
    none
  )
)

(define-read-only (get-total-temp-files)
  (var-get total-temp-files)
)

(define-read-only (get-total-promoted)
  (var-get total-promoted)
)

(define-read-only (get-user-stats (user principal))
  (default-to { temp-count: u0, promoted-count: u0 } (map-get? user-file-stats { owner: user }))
)

(define-read-only (is-promoted (file-id uint))
  (match (map-get? temp-files { file-id: file-id })
    file (get promoted file)
    false
  )
)

(define-read-only (get-version-history (base-name (string-ascii 128)) (owner principal))
  (map-get? version-chain { base-name: base-name, owner: owner })
)

(define-read-only (get-promotion-rate (user principal))
  (let
    (
      (stats (get-user-stats user))
      (temp-count (get temp-count stats))
      (promoted-count (get promoted-count stats))
    )
    (if (> temp-count u0)
      (some (/ (* promoted-count u100) temp-count))
      none
    )
  )
)

;; Public Functions
(define-public (register-temp-file (temp-name (string-ascii 256)))
  (let
    (
      (file-id (var-get next-file-id))
      (caller tx-sender)
      (version (extract-version temp-name))
    )
    ;; Validate inputs
    (asserts! (> (len temp-name) u0) err-invalid-name)
    (asserts! (is-temp-pattern temp-name) err-invalid-name)
    
    ;; Check if temp file already exists
    (asserts! (is-none (map-get? temp-name-registry { temp-name: temp-name, owner: caller })) err-already-exists)
    
    ;; Create temp file entry
    (map-set temp-files
      { file-id: file-id }
      {
        owner: caller,
        temp-name: temp-name,
        tidy-name: none,
        version: version,
        registered-at: stacks-block-height,
        promoted: false,
        promoted-at: none
      }
    )
    
    ;; Create name mapping
    (map-set temp-name-registry
      { temp-name: temp-name, owner: caller }
      { file-id: file-id }
    )
    
    ;; Update counters
    (var-set next-file-id (+ file-id u1))
    (var-set total-temp-files (+ (var-get total-temp-files) u1))
    (increment-user-stats caller false)
    
    (ok file-id)
  )
)

(define-public (promote-file (file-id uint) (tidy-name (string-ascii 256)))
  (let
    (
      (file (unwrap! (map-get? temp-files { file-id: file-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    ;; Check if already promoted
    (asserts! (not (get promoted file)) err-already-promoted)
    ;; Validate tidy name
    (asserts! (> (len tidy-name) u0) err-invalid-name)
    ;; Check if tidy name is available
    (asserts! (is-none (map-get? tidy-name-registry { tidy-name: tidy-name, owner: caller })) err-already-exists)
    
    ;; Update file to promoted
    (map-set temp-files
      { file-id: file-id }
      (merge file {
        tidy-name: (some tidy-name),
        promoted: true,
        promoted-at: (some stacks-block-height)
      })
    )
    
    ;; Create tidy name mapping
    (map-set tidy-name-registry
      { tidy-name: tidy-name, owner: caller }
      { file-id: file-id }
    )
    
    ;; Update counters
    (var-set total-promoted (+ (var-get total-promoted) u1))
    (increment-user-stats caller true)
    
    (ok true)
  )
)

(define-public (bulk-promote (file-ids (list 20 uint)) (base-tidy-name (string-ascii 200)))
  (ok (map promote-single-file file-ids))
)

(define-private (promote-single-file (file-id uint))
  (match (map-get? temp-files { file-id: file-id })
    file
      (if (and (is-eq (get owner file) tx-sender) (not (get promoted file)))
        (let
          (
            (auto-tidy-name (get temp-name file))
          )
          (map-set temp-files
            { file-id: file-id }
            (merge file {
              tidy-name: (some auto-tidy-name),
              promoted: true,
              promoted-at: (some stacks-block-height)
            })
          )
          (var-set total-promoted (+ (var-get total-promoted) u1))
          true
        )
        false
      )
    false
  )
)

(define-public (update-tidy-name (file-id uint) (new-tidy-name (string-ascii 256)))
  (let
    (
      (file (unwrap! (map-get? temp-files { file-id: file-id }) err-not-found))
      (caller tx-sender)
      (old-tidy-name (unwrap! (get tidy-name file) err-not-found))
    )
    ;; Verify ownership and promotion status
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    (asserts! (get promoted file) err-not-found)
    (asserts! (> (len new-tidy-name) u0) err-invalid-name)
    
    ;; Remove old tidy name mapping
    (map-delete tidy-name-registry { tidy-name: old-tidy-name, owner: caller })
    
    ;; Update file
    (map-set temp-files
      { file-id: file-id }
      (merge file { tidy-name: (some new-tidy-name) })
    )
    
    ;; Create new tidy name mapping
    (map-set tidy-name-registry
      { tidy-name: new-tidy-name, owner: caller }
      { file-id: file-id }
    )
    
    (ok true)
  )
)

(define-public (delete-temp-file (file-id uint))
  (let
    (
      (file (unwrap! (map-get? temp-files { file-id: file-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    
    ;; Delete mappings
    (map-delete temp-files { file-id: file-id })
    (map-delete temp-name-registry { temp-name: (get temp-name file), owner: caller })
    
    ;; Delete tidy name mapping if promoted
    (match (get tidy-name file)
      tidy-name (map-delete tidy-name-registry { tidy-name: tidy-name, owner: caller })
      true
    )
    
    ;; Update counters
    (var-set total-temp-files (- (var-get total-temp-files) u1))
    (if (get promoted file)
      (var-set total-promoted (- (var-get total-promoted) u1))
      true
    )
    
    (ok true)
  )
)

(define-public (revert-promotion (file-id uint))
  (let
    (
      (file (unwrap! (map-get? temp-files { file-id: file-id }) err-not-found))
      (caller tx-sender)
      (tidy-name (unwrap! (get tidy-name file) err-not-found))
    )
    ;; Verify ownership and promotion status
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    (asserts! (get promoted file) err-not-found)
    
    ;; Remove tidy name mapping
    (map-delete tidy-name-registry { tidy-name: tidy-name, owner: caller })
    
    ;; Revert file to unpromoted state
    (map-set temp-files
      { file-id: file-id }
      (merge file {
        tidy-name: none,
        promoted: false,
        promoted-at: none
      })
    )
    
    ;; Update counters
    (var-set total-promoted (- (var-get total-promoted) u1))
    
    (ok true)
  )
)

;; title: temp-to-tidy-transmogrifier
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

