;; Credential Verification Smart Contract
;; Validates academic and professional qualifications for university staff

;; Constants for error handling
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u201))
(define-constant ERR-CREDENTIAL-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-INPUT (err u203))
(define-constant ERR-EXPIRED-CREDENTIAL (err u204))
(define-constant ERR-INVALID-ISSUER (err u205))
(define-constant ERR-CREDENTIAL-REVOKED (err u206))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Credential status constants
(define-constant STATUS-VALID u1)
(define-constant STATUS-EXPIRED u2)
(define-constant STATUS-REVOKED u3)
(define-constant STATUS-PENDING u4)

;; Credential type constants
(define-constant TYPE-ACADEMIC-DEGREE u1)
(define-constant TYPE-PROFESSIONAL-CERT u2)
(define-constant TYPE-TRAINING-CERT u3)
(define-constant TYPE-LICENSE u4)

;; Credential records mapping
(define-map credential-records
  { credential-id: (string-ascii 50) }
  {
    holder-id: (string-ascii 50),
    credential-type: uint,
    credential-name: (string-ascii 100),
    issuing-institution: (string-ascii 100),
    issuer-contact: (string-ascii 100),
    issue-date: uint,
    expiry-date: uint,
    credential-level: (string-ascii 50),
    field-of-study: (string-ascii 100),
    grade-gpa: (string-ascii 10),
    verification-status: uint,
    digital-signature: (string-ascii 200),
    metadata: (string-ascii 300),
    created-by: principal,
    created-at: uint,
    last-verified: uint
  }
)

;; Authorized issuers mapping
(define-map authorized-issuers
  { issuer: (string-ascii 100) }
  {
    issuer-type: (string-ascii 50),
    authorization-level: uint,
    authorized-by: principal,
    authorization-date: uint,
    contact-info: (string-ascii 200),
    is-active: bool
  }
)

;; Verification auditors mapping
(define-map verification-auditors
  { auditor: principal }
  {
    auditor-name: (string-ascii 100),
    specialization: (string-ascii 100),
    authorized-by: principal,
    authorization-date: uint,
    verification-count: uint,
    is-active: bool
  }
)

;; Verification audit trail
(define-map audit-trail
  { credential-id: (string-ascii 50), audit-id: uint }
  {
    auditor: principal,
    audit-date: uint,
    audit-action: (string-ascii 50),
    previous-status: uint,
    new-status: uint,
    audit-notes: (string-ascii 300),
    verification-method: (string-ascii 50)
  }
)

;; Counter for audit IDs
(define-data-var audit-counter uint u0)

;; Public function to add new credential
(define-public (add-credential
  (credential-id (string-ascii 50))
  (holder-id (string-ascii 50))
  (credential-type uint)
  (credential-name (string-ascii 100))
  (issuing-institution (string-ascii 100))
  (issuer-contact (string-ascii 100))
  (issue-date uint)
  (expiry-date uint)
  (credential-level (string-ascii 50))
  (field-of-study (string-ascii 100))
  (grade-gpa (string-ascii 10))
  (digital-signature (string-ascii 200))
  (metadata (string-ascii 300))
)
  (let 
    (
      (existing-credential (map-get? credential-records { credential-id: credential-id }))
      (issuer-authorized (map-get? authorized-issuers { issuer: issuing-institution }))
      (current-block stacks-block-height)
    )
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (is-none existing-credential) ERR-CREDENTIAL-ALREADY-EXISTS)
    (asserts! (> (len credential-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len holder-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len credential-name) u0) ERR-INVALID-INPUT)
    (asserts! (is-valid-credential-type credential-type) ERR-INVALID-INPUT)
    (asserts! (> issue-date u0) ERR-INVALID-INPUT)
    (asserts! (>= expiry-date issue-date) ERR-INVALID-INPUT)
    
    ;; Check if issuer is authorized (optional validation)
    (if (is-some issuer-authorized)
      (asserts! (get is-active (unwrap-panic issuer-authorized)) ERR-INVALID-ISSUER)
      true
    )
    
    (map-set credential-records
      { credential-id: credential-id }
      {
        holder-id: holder-id,
        credential-type: credential-type,
        credential-name: credential-name,
        issuing-institution: issuing-institution,
        issuer-contact: issuer-contact,
        issue-date: issue-date,
        expiry-date: expiry-date,
        credential-level: credential-level,
        field-of-study: field-of-study,
        grade-gpa: grade-gpa,
        verification-status: STATUS-PENDING,
        digital-signature: digital-signature,
        metadata: metadata,
        created-by: tx-sender,
        created-at: current-block,
        last-verified: u0
      }
    )
    (ok true)
  )
)

;; Public function to verify credential authenticity
(define-public (verify-credential
  (credential-id (string-ascii 50))
  (verification-method (string-ascii 50))
  (audit-notes (string-ascii 300))
)
  (let 
    (
      (credential-data (unwrap! (map-get? credential-records { credential-id: credential-id }) ERR-CREDENTIAL-NOT-FOUND))
      (current-block stacks-block-height)
      (audit-id (+ (var-get audit-counter) u1))
      (current-status (get verification-status credential-data))
      (is-expired (> current-block (get expiry-date credential-data)))
      (new-status (if is-expired STATUS-EXPIRED STATUS-VALID))
    )
    (asserts! (is-authorized-auditor tx-sender) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq current-status STATUS-REVOKED)) ERR-CREDENTIAL-REVOKED)
    
    ;; Update credential verification status
    (map-set credential-records
      { credential-id: credential-id }
      (merge credential-data {
        verification-status: new-status,
        last-verified: current-block
      })
    )
    
    ;; Record audit trail
    (map-set audit-trail
      { credential-id: credential-id, audit-id: audit-id }
      {
        auditor: tx-sender,
        audit-date: current-block,
        audit-action: "VERIFICATION",
        previous-status: current-status,
        new-status: new-status,
        audit-notes: audit-notes,
        verification-method: verification-method
      }
    )
    
    ;; Update audit counter and auditor verification count
    (var-set audit-counter audit-id)
    (update-auditor-count tx-sender)
    
    (ok new-status)
  )
)

;; Public function to update credential status
(define-public (update-credential-status
  (credential-id (string-ascii 50))
  (new-status uint)
  (audit-notes (string-ascii 300))
)
  (let 
    (
      (credential-data (unwrap! (map-get? credential-records { credential-id: credential-id }) ERR-CREDENTIAL-NOT-FOUND))
      (current-block stacks-block-height)
      (audit-id (+ (var-get audit-counter) u1))
      (current-status (get verification-status credential-data))
    )
    (asserts! (is-authorized-auditor tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-INPUT)
    
    ;; Update credential status
    (map-set credential-records
      { credential-id: credential-id }
      (merge credential-data {
        verification-status: new-status,
        last-verified: current-block
      })
    )
    
    ;; Record audit trail
    (map-set audit-trail
      { credential-id: credential-id, audit-id: audit-id }
      {
        auditor: tx-sender,
        audit-date: current-block,
        audit-action: "STATUS_UPDATE",
        previous-status: current-status,
        new-status: new-status,
        audit-notes: audit-notes,
        verification-method: "MANUAL_UPDATE"
      }
    )
    
    ;; Update audit counter
    (var-set audit-counter audit-id)
    
    (ok true)
  )
)

;; Public function to authorize issuer
(define-public (authorize-issuer
  (issuer (string-ascii 100))
  (issuer-type (string-ascii 50))
  (authorization-level uint)
  (contact-info (string-ascii 200))
)
  (let 
    ((current-block stacks-block-height))
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    (asserts! (> (len issuer) u0) ERR-INVALID-INPUT)
    
    (map-set authorized-issuers
      { issuer: issuer }
      {
        issuer-type: issuer-type,
        authorization-level: authorization-level,
        authorized-by: tx-sender,
        authorization-date: current-block,
        contact-info: contact-info,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Public function to register verification auditor
(define-public (register-auditor
  (auditor principal)
  (auditor-name (string-ascii 100))
  (specialization (string-ascii 100))
)
  (let 
    ((current-block stacks-block-height))
    (asserts! (is-authorized-admin) ERR-UNAUTHORIZED)
    
    (map-set verification-auditors
      { auditor: auditor }
      {
        auditor-name: auditor-name,
        specialization: specialization,
        authorized-by: tx-sender,
        authorization-date: current-block,
        verification-count: u0,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Private function to update auditor verification count
(define-private (update-auditor-count (auditor principal))
  (let 
    ((auditor-data (map-get? verification-auditors { auditor: auditor })))
    (if (is-some auditor-data)
      (map-set verification-auditors
        { auditor: auditor }
        (merge (unwrap-panic auditor-data) {
          verification-count: (+ (get verification-count (unwrap-panic auditor-data)) u1)
        })
      )
      false
    )
  )
)

;; Read-only function to get credential details
(define-read-only (get-credential-details (credential-id (string-ascii 50)))
  (map-get? credential-records { credential-id: credential-id })
)

;; Read-only function to check if credential is valid
(define-read-only (is-credential-valid (credential-id (string-ascii 50)))
  (let 
    ((credential-data (map-get? credential-records { credential-id: credential-id })))
    (if (is-some credential-data)
      (let 
        ((status (get verification-status (unwrap-panic credential-data)))
         (expiry (get expiry-date (unwrap-panic credential-data))))
        (and 
          (is-eq status STATUS-VALID)
          (<= stacks-block-height expiry)
        )
      )
      false
    )
  )
)

;; Read-only function to check if user is authorized admin
(define-read-only (is-authorized-admin)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Read-only function to check if user is authorized auditor
(define-read-only (is-authorized-auditor (auditor principal))
  (let 
    ((auditor-data (map-get? verification-auditors { auditor: auditor })))
    (if (is-some auditor-data)
      (get is-active (unwrap-panic auditor-data))
      (is-authorized-admin)
    )
  )
)

;; Read-only function to validate credential type
(define-read-only (is-valid-credential-type (cred-type uint))
  (or 
    (is-eq cred-type TYPE-ACADEMIC-DEGREE)
    (is-eq cred-type TYPE-PROFESSIONAL-CERT)
    (is-eq cred-type TYPE-TRAINING-CERT)
    (is-eq cred-type TYPE-LICENSE)
  )
)

;; Read-only function to validate verification status
(define-read-only (is-valid-status (status uint))
  (or 
    (is-eq status STATUS-VALID)
    (is-eq status STATUS-EXPIRED)
    (is-eq status STATUS-REVOKED)
    (is-eq status STATUS-PENDING)
  )
)

;; Read-only function to get audit record
(define-read-only (get-audit-record
  (credential-id (string-ascii 50))
  (audit-id uint)
)
  (map-get? audit-trail { credential-id: credential-id, audit-id: audit-id })
)

;; Read-only function to get authorized issuer info
(define-read-only (get-issuer-info (issuer (string-ascii 100)))
  (map-get? authorized-issuers { issuer: issuer })
)

;; Read-only function to get auditor information
(define-read-only (get-auditor-info (auditor principal))
  (map-get? verification-auditors { auditor: auditor })
)

;; Read-only function to get current audit counter
(define-read-only (get-audit-counter)
  (var-get audit-counter)
)

;; Read-only function to check if credential is expired
(define-read-only (is-credential-expired (credential-id (string-ascii 50)))
  (let 
    ((credential-data (map-get? credential-records { credential-id: credential-id })))
    (if (is-some credential-data)
      (> stacks-block-height (get expiry-date (unwrap-panic credential-data)))
      false
    )
  )
)

;; title: credential-verification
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

