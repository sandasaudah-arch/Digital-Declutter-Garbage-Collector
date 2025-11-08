;; Duplicate File Hash Herder
;; Finds clones with different names and identical chaos
;; This contract identifies and manages duplicate files based on content hashing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-hash (err u203))
(define-constant err-invalid-name (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-no-duplicates (err u206))

;; Data Variables
(define-data-var total-files uint u0)
(define-data-var total-duplicates-found uint u0)
(define-data-var next-file-id uint u1)

;; Data Maps
(define-map files
  { file-id: uint }
  {
    owner: principal,
    filename: (string-ascii 256),
    file-hash: (buff 32),
    file-size: uint,
    registered-at: uint,
    is-duplicate: bool
  }
)

(define-map hash-registry
  { file-hash: (buff 32) }
  {
    first-file-id: uint,
    duplicate-count: uint,
    total-size: uint
  }
)

(define-map file-by-hash-and-owner
  { file-hash: (buff 32), owner: principal }
  { file-id: uint }
)

(define-map user-file-count
  { owner: principal }
  { count: uint, duplicate-count: uint }
)

(define-map duplicate-groups
  { group-id: uint }
  {
    file-hash: (buff 32),
    member-count: uint
  }
)

(define-map hash-to-group
  { file-hash: (buff 32) }
  { group-id: uint }
)

;; Private Functions
(define-private (is-valid-hash (hash (buff 32)))
  (is-eq (len hash) u32)
)

(define-private (increment-user-file-count (user principal) (is-duplicate bool))
  (let
    (
      (current-data (default-to { count: u0, duplicate-count: u0 } (map-get? user-file-count { owner: user })))
    )
    (map-set user-file-count
      { owner: user }
      {
        count: (+ (get count current-data) u1),
        duplicate-count: (if is-duplicate (+ (get duplicate-count current-data) u1) (get duplicate-count current-data))
      }
    )
  )
)

;; Read-only Functions
(define-read-only (get-file (file-id uint))
  (map-get? files { file-id: file-id })
)

(define-read-only (get-hash-info (file-hash (buff 32)))
  (map-get? hash-registry { file-hash: file-hash })
)

(define-read-only (get-total-files)
  (var-get total-files)
)

(define-read-only (get-total-duplicates)
  (var-get total-duplicates-found)
)

(define-read-only (get-user-stats (user principal))
  (default-to { count: u0, duplicate-count: u0 } (map-get? user-file-count { owner: user }))
)

(define-read-only (is-duplicate-hash (file-hash (buff 32)))
  (match (map-get? hash-registry { file-hash: file-hash })
    registry (> (get duplicate-count registry) u0)
    false
  )
)

(define-read-only (get-duplicate-count (file-hash (buff 32)))
  (match (map-get? hash-registry { file-hash: file-hash })
    registry (get duplicate-count registry)
    u0
  )
)

(define-read-only (get-file-by-hash (file-hash (buff 32)) (owner principal))
  (match (map-get? file-by-hash-and-owner { file-hash: file-hash, owner: owner })
    entry (map-get? files { file-id: (get file-id entry) })
    none
  )
)

(define-read-only (get-duplicate-group (file-hash (buff 32)))
  (match (map-get? hash-to-group { file-hash: file-hash })
    group-ref (map-get? duplicate-groups { group-id: (get group-id group-ref) })
    none
  )
)

;; Public Functions
(define-public (register-file (filename (string-ascii 256)) (file-hash (buff 32)) (file-size uint))
  (let
    (
      (file-id (var-get next-file-id))
      (caller tx-sender)
      (existing-hash-info (map-get? hash-registry { file-hash: file-hash }))
      (is-duplicate (is-some existing-hash-info))
    )
    ;; Validate inputs
    (asserts! (> (len filename) u0) err-invalid-name)
    (asserts! (is-valid-hash file-hash) err-invalid-hash)
    (asserts! (> file-size u0) err-invalid-name)
    
    ;; Check if user already registered this hash
    (asserts! (is-none (map-get? file-by-hash-and-owner { file-hash: file-hash, owner: caller })) err-already-exists)
    
    ;; Create file entry
    (map-set files
      { file-id: file-id }
      {
        owner: caller,
        filename: filename,
        file-hash: file-hash,
        file-size: file-size,
        registered-at: stacks-block-height,
        is-duplicate: is-duplicate
      }
    )
    
    ;; Create owner-hash mapping
    (map-set file-by-hash-and-owner
      { file-hash: file-hash, owner: caller }
      { file-id: file-id }
    )
    
    ;; Update hash registry
    (match existing-hash-info
      registry
        (begin
          (map-set hash-registry
            { file-hash: file-hash }
            {
              first-file-id: (get first-file-id registry),
              duplicate-count: (+ (get duplicate-count registry) u1),
              total-size: (+ (get total-size registry) file-size)
            }
          )
          (var-set total-duplicates-found (+ (var-get total-duplicates-found) u1))
        )
        (map-set hash-registry
          { file-hash: file-hash }
          {
            first-file-id: file-id,
            duplicate-count: u0,
            total-size: file-size
          }
        )
    )
    
    ;; Update counters
    (var-set next-file-id (+ file-id u1))
    (var-set total-files (+ (var-get total-files) u1))
    (increment-user-file-count caller is-duplicate)
    
    (ok { file-id: file-id, is-duplicate: is-duplicate })
  )
)

(define-public (find-duplicates (file-hash (buff 32)))
  (let
    (
      (hash-info (unwrap! (map-get? hash-registry { file-hash: file-hash }) err-not-found))
    )
    (asserts! (> (get duplicate-count hash-info) u0) err-no-duplicates)
    (ok hash-info)
  )
)

(define-public (mark-as-resolved (file-id uint))
  (let
    (
      (file (unwrap! (map-get? files { file-id: file-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    
    ;; Update file to mark as not duplicate
    (map-set files
      { file-id: file-id }
      (merge file { is-duplicate: false })
    )
    
    (ok true)
  )
)

(define-public (update-filename (file-id uint) (new-filename (string-ascii 256)))
  (let
    (
      (file (unwrap! (map-get? files { file-id: file-id }) err-not-found))
      (caller tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    (asserts! (> (len new-filename) u0) err-invalid-name)
    
    ;; Update file
    (map-set files
      { file-id: file-id }
      (merge file { filename: new-filename })
    )
    
    (ok true)
  )
)

(define-public (delete-file (file-id uint))
  (let
    (
      (file (unwrap! (map-get? files { file-id: file-id }) err-not-found))
      (caller tx-sender)
      (file-hash (get file-hash file))
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner file) caller) err-unauthorized)
    
    ;; Delete file and mapping
    (map-delete files { file-id: file-id })
    (map-delete file-by-hash-and-owner { file-hash: file-hash, owner: caller })
    
    ;; Update counters
    (var-set total-files (- (var-get total-files) u1))
    
    (ok true)
  )
)

(define-public (create-duplicate-group (file-hash (buff 32)))
  (let
    (
      (hash-info (unwrap! (map-get? hash-registry { file-hash: file-hash }) err-not-found))
      (group-id (var-get next-file-id))
    )
    ;; Check if duplicates exist
    (asserts! (> (get duplicate-count hash-info) u0) err-no-duplicates)
    ;; Check if group doesn't already exist
    (asserts! (is-none (map-get? hash-to-group { file-hash: file-hash })) err-already-exists)
    
    ;; Create group
    (map-set duplicate-groups
      { group-id: group-id }
      {
        file-hash: file-hash,
        member-count: (+ (get duplicate-count hash-info) u1)
      }
    )
    
    ;; Map hash to group
    (map-set hash-to-group
      { file-hash: file-hash }
      { group-id: group-id }
    )
    
    (ok group-id)
  )
)

(define-public (get-storage-waste (file-hash (buff 32)))
  (let
    (
      (hash-info (unwrap! (map-get? hash-registry { file-hash: file-hash }) err-not-found))
    )
    (ok {
      duplicate-count: (get duplicate-count hash-info),
      wasted-space: (* (get duplicate-count hash-info) (get total-size hash-info))
    })
  )
)

;; title: duplicate-file-hash-herder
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

