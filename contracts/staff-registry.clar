;; Staff Registry Smart Contract
;; Manages university staff employment records and verification

;; Constants for error handling
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-STAFF-NOT-FOUND (err u101))
(define-constant ERR-STAFF-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-PERMISSION-DENIED (err u105))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Employment status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-SUSPENDED u2)
(define-constant STATUS-TERMINATED u3)
(define-constant STATUS-RETIRED u4)

;; Staff member data structure
(define-map staff-records
  { staff-id: (string-ascii 50) }
  {
    employee-id: (string-ascii 20),
    full-name: (string-ascii 100),
    department: (string-ascii 50),
    position: (string-ascii 50),
    employment-status: uint,
    hire-date: uint,
    institution: (string-ascii 100),
    supervisor: (string-ascii 50),
    salary-grade: uint,
    registered-by: principal,
    last-updated: uint,
    is-verified: bool
  }
)

;; Administrative roles mapping
(define-map admin-roles
  { user: principal }
  { role: (string-ascii 20), granted-by: principal, granted-at: uint }
)

;; Department administrators mapping
(define-map department-admins
  { department: (string-ascii 50) }
  { admin: principal, appointed-by: principal, appointed-at: uint }
)

;; Staff verification history
(define-map verification-history
  { staff-id: (string-ascii 50), verification-id: uint }
  {
    verifier: principal,
    verification-date: uint,
    verification-type: (string-ascii 30),
    result: bool,
    notes: (string-ascii 200)
  }
)

;; Counter for verification IDs
(define-data-var verification-counter uint u0)

;; Public function to register new staff member
(define-public (register-staff 
  (staff-id (string-ascii 50))
  (employee-id (string-ascii 20))
  (full-name (string-ascii 100))
  (department (string-ascii 50))
  (position (string-ascii 50))
  (hire-date uint)
  (institution (string-ascii 100))
  (supervisor (string-ascii 50))
  (salary-grade uint)
)
  (let 
    (
      (existing-staff (map-get? staff-records { staff-id: staff-id }))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (is-none existing-staff) ERR-STAFF-ALREADY-EXISTS)
    (asserts! (> (len staff-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len full-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len department) u0) ERR-INVALID-INPUT)
    (asserts! (> hire-date u0) ERR-INVALID-INPUT)
    
    (map-set staff-records
      { staff-id: staff-id }
      {
        employee-id: employee-id,
        full-name: full-name,
        department: department,
        position: position,
        employment-status: STATUS-ACTIVE,
        hire-date: hire-date,
        institution: institution,
        supervisor: supervisor,
        salary-grade: salary-grade,
        registered-by: tx-sender,
        last-updated: current-block,
        is-verified: false
      }
    )
    (ok true)
  )
)

;; Public function to update employment status
(define-public (update-employment-status 
  (staff-id (string-ascii 50))
  (new-status uint)
)
  (let 
    (
      (staff-data (unwrap! (map-get? staff-records { staff-id: staff-id }) ERR-STAFF-NOT-FOUND))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized-for-staff staff-id) ERR-UNAUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    
    (map-set staff-records
      { staff-id: staff-id }
      (merge staff-data {
        employment-status: new-status,
        last-updated: current-block
      })
    )
    (ok true)
  )
)

;; Public function to verify staff employment
(define-public (verify-staff-employment 
  (staff-id (string-ascii 50))
  (verification-type (string-ascii 30))
  (notes (string-ascii 200))
)
  (let 
    (
      (staff-data (unwrap! (map-get? staff-records { staff-id: staff-id }) ERR-STAFF-NOT-FOUND))
      (verification-id (+ (var-get verification-counter) u1))
      (current-block stacks-block-height)
      (is-currently-active (is-eq (get employment-status staff-data) STATUS-ACTIVE))
    )
    (asserts! (is-authorized-verifier) ERR-UNAUTHORIZED)
    
    ;; Update staff record verification status if currently active
    (if is-currently-active
      (map-set staff-records
        { staff-id: staff-id }
        (merge staff-data { is-verified: true, last-updated: current-block })
      )
      false
    )
    
    ;; Record verification in history
    (map-set verification-history
      { staff-id: staff-id, verification-id: verification-id }
      {
        verifier: tx-sender,
        verification-date: current-block,
        verification-type: verification-type,
        result: is-currently-active,
        notes: notes
      }
    )
    
    ;; Update verification counter
    (var-set verification-counter verification-id)
    
    (ok is-currently-active)
  )
)

;; Public function to grant admin role
(define-public (grant-admin-role 
  (user principal)
  (role (string-ascii 20))
)
  (let 
    ((current-block stacks-block-height))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set admin-roles
      { user: user }
      {
        role: role,
        granted-by: tx-sender,
        granted-at: current-block
      }
    )
    (ok true)
  )
)

;; Public function to assign department admin
(define-public (assign-department-admin 
  (department (string-ascii 50))
  (admin principal)
)
  (let 
    ((current-block stacks-block-height))
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    
    (map-set department-admins
      { department: department }
      {
        admin: admin,
        appointed-by: tx-sender,
        appointed-at: current-block
      }
    )
    (ok true)
  )
)

;; Read-only function to get staff information
(define-read-only (get-staff-info (staff-id (string-ascii 50)))
  (map-get? staff-records { staff-id: staff-id })
)

;; Read-only function to check if user is authorized admin
(define-read-only (is-authorized-admin)
  (or 
    (is-eq tx-sender CONTRACT-OWNER)
    (is-some (map-get? admin-roles { user: tx-sender }))
  )
)

;; Read-only function to check if user can modify specific staff record
(define-read-only (is-authorized-for-staff (staff-id (string-ascii 50)))
  (let 
    ((staff-data (map-get? staff-records { staff-id: staff-id })))
    (if (is-some staff-data)
      (let 
        ((department (get department (unwrap-panic staff-data)))
         (dept-admin (map-get? department-admins { department: department })))
        (or 
          (is-authorized-admin)
          (and 
            (is-some dept-admin)
            (is-eq tx-sender (get admin (unwrap-panic dept-admin)))
          )
        )
      )
      false
    )
  )
)

;; Read-only function to check if user is authorized verifier
(define-read-only (is-authorized-verifier)
  (is-authorized-admin)
)

;; Read-only function to validate employment status
(define-read-only (is-valid-status (status uint))
  (or 
    (is-eq status STATUS-ACTIVE)
    (is-eq status STATUS-SUSPENDED)
    (is-eq status STATUS-TERMINATED)
    (is-eq status STATUS-RETIRED)
  )
)

;; Read-only function to get verification history
(define-read-only (get-verification-record 
  (staff-id (string-ascii 50))
  (verification-id uint)
)
  (map-get? verification-history { staff-id: staff-id, verification-id: verification-id })
)

;; Read-only function to check staff employment status
(define-read-only (is-staff-active (staff-id (string-ascii 50)))
  (let 
    ((staff-data (map-get? staff-records { staff-id: staff-id })))
    (if (is-some staff-data)
      (is-eq (get employment-status (unwrap-panic staff-data)) STATUS-ACTIVE)
      false
    )
  )
)

;; Read-only function to get current verification counter
(define-read-only (get-verification-counter)
  (var-get verification-counter)
)

;; Read-only function to get admin role information
(define-read-only (get-admin-role (user principal))
  (map-get? admin-roles { user: user })
)

;; Read-only function to get department admin
(define-read-only (get-department-admin (department (string-ascii 50)))
  (map-get? department-admins { department: department })
)

;; title: staff-registry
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

