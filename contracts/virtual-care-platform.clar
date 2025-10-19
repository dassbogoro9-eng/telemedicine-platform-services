;; Virtual Care Platform Contract
;; Manages telemedicine appointments, prescriptions, and billing coordination

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-APPOINTMENT-NOT-FOUND (err u201))
(define-constant ERR-INVALID-STATUS (err u202))
(define-constant ERR-PRESCRIPTION-NOT-FOUND (err u203))
(define-constant ERR-PROVIDER-NOT-VERIFIED (err u204))

;; Data variables
(define-data-var platform-admin principal tx-sender)
(define-data-var appointment-counter uint u0)
(define-data-var prescription-counter uint u0)

;; Data maps
(define-map appointments
  uint
  {
    patient: principal,
    provider: principal,
    scheduled-time: uint,
    duration-minutes: uint,
    status: (string-ascii 15),
    session-type: (string-ascii 20),
    consultation-fee: uint,
    paid: bool
  }
)

(define-map healthcare-providers
  principal
  {
    verified: bool,
    specialization: (string-ascii 30),
    license-number: (string-ascii 20),
    consultation-rate: uint
  }
)

(define-map prescriptions
  uint
  {
    appointment-id: uint,
    patient: principal,
    provider: principal,
    medication: (string-ascii 50),
    dosage: (string-ascii 30),
    instructions: (string-ascii 100),
    issued-at: uint,
    filled: bool
  }
)

(define-map patient-records
  principal
  {
    registered: bool,
    emergency-contact: (optional principal),
    insurance-verified: bool
  }
)

;; Private functions
(define-private (is-admin (caller principal))
  (is-eq caller (var-get platform-admin))
)

(define-private (is-valid-appointment-status (status (string-ascii 15)))
  (or (is-eq status "scheduled")
      (is-eq status "in-progress")
      (is-eq status "completed")
      (is-eq status "cancelled"))
)

;; Public functions
(define-public (register-provider 
                 (provider principal)
                 (specialization (string-ascii 30))
                 (license-number (string-ascii 20))
                 (consultation-rate uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (map-set healthcare-providers provider
      {
        verified: true,
        specialization: specialization,
        license-number: license-number,
        consultation-rate: consultation-rate
      }
    )
    (ok true)
  )
)

(define-public (register-patient (emergency-contact (optional principal)))
  (begin
    (map-set patient-records tx-sender
      {
        registered: true,
        emergency-contact: emergency-contact,
        insurance-verified: false
      }
    )
    (ok true)
  )
)

(define-public (schedule-appointment 
                 (provider principal)
                 (scheduled-time uint)
                 (duration-minutes uint)
                 (session-type (string-ascii 20)))
  (let ((appointment-id (+ (var-get appointment-counter) u1))
        (provider-info (unwrap! (map-get? healthcare-providers provider) ERR-PROVIDER-NOT-VERIFIED)))
    (asserts! (get verified provider-info) ERR-PROVIDER-NOT-VERIFIED)
    
    (map-set appointments appointment-id
      {
        patient: tx-sender,
        provider: provider,
        scheduled-time: scheduled-time,
        duration-minutes: duration-minutes,
        status: "scheduled",
        session-type: session-type,
        consultation-fee: (get consultation-rate provider-info),
        paid: false
      }
    )
    
    (var-set appointment-counter appointment-id)
    (ok appointment-id)
  )
)

(define-public (update-appointment-status 
                 (appointment-id uint)
                 (new-status (string-ascii 15)))
  (let ((appointment (unwrap! (map-get? appointments appointment-id) ERR-APPOINTMENT-NOT-FOUND)))
    (asserts! (or (is-eq tx-sender (get patient appointment))
                  (is-eq tx-sender (get provider appointment))
                  (is-admin tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-appointment-status new-status) ERR-INVALID-STATUS)
    
    (map-set appointments appointment-id
      (merge appointment { status: new-status })
    )
    (ok true)
  )
)

(define-public (issue-prescription 
                 (appointment-id uint)
                 (medication (string-ascii 50))
                 (dosage (string-ascii 30))
                 (instructions (string-ascii 100)))
  (let ((appointment (unwrap! (map-get? appointments appointment-id) ERR-APPOINTMENT-NOT-FOUND))
        (prescription-id (+ (var-get prescription-counter) u1)))
    (asserts! (is-eq tx-sender (get provider appointment)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status appointment) "completed") ERR-INVALID-STATUS)
    
    (map-set prescriptions prescription-id
      {
        appointment-id: appointment-id,
        patient: (get patient appointment),
        provider: tx-sender,
        medication: medication,
        dosage: dosage,
        instructions: instructions,
        issued-at: stacks-block-height,
        filled: false
      }
    )
    
    (var-set prescription-counter prescription-id)
    (ok prescription-id)
  )
)

(define-public (process-payment (appointment-id uint))
  (let ((appointment (unwrap! (map-get? appointments appointment-id) ERR-APPOINTMENT-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get patient appointment)) ERR-NOT-AUTHORIZED)
    
    (map-set appointments appointment-id
      (merge appointment { paid: true })
    )
    (ok true)
  )
)

(define-public (mark-prescription-filled (prescription-id uint))
  (let ((prescription (unwrap! (map-get? prescriptions prescription-id) ERR-PRESCRIPTION-NOT-FOUND)))
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    
    (map-set prescriptions prescription-id
      (merge prescription { filled: true })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-appointment (appointment-id uint))
  (map-get? appointments appointment-id)
)

(define-read-only (get-provider-info (provider principal))
  (map-get? healthcare-providers provider)
)

(define-read-only (get-prescription (prescription-id uint))
  (map-get? prescriptions prescription-id)
)

(define-read-only (get-patient-record (patient principal))
  (map-get? patient-records patient)
)

(define-read-only (get-platform-stats)
  {
    admin: (var-get platform-admin),
    total-appointments: (var-get appointment-counter),
    total-prescriptions: (var-get prescription-counter)
  }
)


;; title: virtual-care-platform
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

