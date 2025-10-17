;; title: volunteer-coordination-registry
;; version: 1.0.0
;; summary: Track volunteer opportunities, skill matching, time contributions, and impact measurement
;; description: A comprehensive system for managing volunteer coordination across community organizations

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-params (err u102))
(define-constant err-already-registered (err u103))
(define-constant err-insufficient-privileges (err u104))
(define-constant err-opportunity-full (err u105))

;; data vars
(define-data-var next-volunteer-id uint u1)
(define-data-var next-opportunity-id uint u1)
(define-data-var next-organization-id uint u1)
(define-data-var total-volunteer-hours uint u0)
(define-data-var total-opportunities-created uint u0)

;; data maps
;; Volunteer profiles with skills and availability
(define-map volunteers
  { volunteer-id: uint }
  {
    address: principal,
    name: (string-ascii 100),
    skills: (list 10 (string-ascii 50)),
    availability: (string-ascii 200),
    total-hours: uint,
    opportunities-completed: uint,
    reputation-score: uint,
    is-active: bool,
    registered-at: uint
  }
)

;; Organizations that create volunteer opportunities
(define-map organizations
  { org-id: uint }
  {
    address: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    contact-info: (string-ascii 200),
    opportunities-created: uint,
    total-volunteer-hours: uint,
    is-verified: bool,
    created-at: uint
  }
)

;; Volunteer opportunities posted by organizations
(define-map opportunities
  { opportunity-id: uint }
  {
    organization-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    required-skills: (list 5 (string-ascii 50)),
    location: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    max-volunteers: uint,
    current-volunteers: uint,
    hours-estimate: uint,
    category: (string-ascii 50),
    is-active: bool,
    created-at: uint
  }
)

;; Track volunteer applications and assignments
(define-map volunteer-assignments
  { volunteer-id: uint, opportunity-id: uint }
  {
    status: (string-ascii 20),
    applied-at: uint,
    approved-at: (optional uint),
    completed-at: (optional uint),
    hours-contributed: uint,
    feedback-rating: (optional uint),
    feedback-comment: (optional (string-ascii 500))
  }
)

;; Map volunteer addresses to their IDs
(define-map volunteer-address-to-id
  { address: principal }
  { volunteer-id: uint }
)

;; Map organization addresses to their IDs
(define-map org-address-to-id
  { address: principal }
  { org-id: uint }
)

;; Track skill categories and their popularity
(define-map skill-stats
  { skill: (string-ascii 50) }
  {
    volunteers-count: uint,
    opportunities-count: uint,
    total-hours: uint
  }
)

;; private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (update-skill-stats (skill (string-ascii 50)) (hours uint))
  (let (
    (current-stats (default-to 
      { volunteers-count: u0, opportunities-count: u0, total-hours: u0 }
      (map-get? skill-stats { skill: skill })
    ))
  )
    (map-set skill-stats
      { skill: skill }
      {
        volunteers-count: (get volunteers-count current-stats),
        opportunities-count: (+ (get opportunities-count current-stats) u1),
        total-hours: (+ (get total-hours current-stats) hours)
      }
    )
  )
)

(define-private (validate-volunteer-exists (volunteer-id uint))
  (is-some (map-get? volunteers { volunteer-id: volunteer-id }))
)

(define-private (validate-organization-exists (org-id uint))
  (is-some (map-get? organizations { org-id: org-id }))
)

;; public functions

;; Register as a volunteer
(define-public (register-volunteer 
  (name (string-ascii 100))
  (skills (list 10 (string-ascii 50)))
  (availability (string-ascii 200))
)
  (let (
    (volunteer-id (var-get next-volunteer-id))
    (existing-volunteer (map-get? volunteer-address-to-id { address: tx-sender }))
  )
    (asserts! (is-none existing-volunteer) err-already-registered)
    (asserts! (> (len name) u0) err-invalid-params)
    
    ;; Create volunteer profile
    (map-set volunteers
      { volunteer-id: volunteer-id }
      {
        address: tx-sender,
        name: name,
        skills: skills,
        availability: availability,
        total-hours: u0,
        opportunities-completed: u0,
        reputation-score: u100,
        is-active: true,
        registered-at: stacks-block-height
      }
    )
    
    ;; Create address to ID mapping
    (map-set volunteer-address-to-id
      { address: tx-sender }
      { volunteer-id: volunteer-id }
    )
    
    ;; Increment volunteer ID counter
    (var-set next-volunteer-id (+ volunteer-id u1))
    
    (ok volunteer-id)
  )
)

;; Register an organization
(define-public (register-organization
  (name (string-ascii 100))
  (description (string-ascii 500))
  (contact-info (string-ascii 200))
)
  (let (
    (org-id (var-get next-organization-id))
    (existing-org (map-get? org-address-to-id { address: tx-sender }))
  )
    (asserts! (is-none existing-org) err-already-registered)
    (asserts! (> (len name) u0) err-invalid-params)
    
    ;; Create organization profile
    (map-set organizations
      { org-id: org-id }
      {
        address: tx-sender,
        name: name,
        description: description,
        contact-info: contact-info,
        opportunities-created: u0,
        total-volunteer-hours: u0,
        is-verified: false,
        created-at: stacks-block-height
      }
    )
    
    ;; Create address to ID mapping
    (map-set org-address-to-id
      { address: tx-sender }
      { org-id: org-id }
    )
    
    ;; Increment organization ID counter
    (var-set next-organization-id (+ org-id u1))
    
    (ok org-id)
  )
)

;; Create a volunteer opportunity
(define-public (create-opportunity
  (title (string-ascii 100))
  (description (string-ascii 500))
  (required-skills (list 5 (string-ascii 50)))
  (location (string-ascii 100))
  (start-date uint)
  (end-date uint)
  (max-volunteers uint)
  (hours-estimate uint)
  (category (string-ascii 50))
)
  (let (
    (opportunity-id (var-get next-opportunity-id))
    (org-mapping (map-get? org-address-to-id { address: tx-sender }))
  )
    (asserts! (is-some org-mapping) err-not-found)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (< start-date end-date) err-invalid-params)
    (asserts! (> max-volunteers u0) err-invalid-params)
    
    (let (
      (org-id (get org-id (unwrap! org-mapping err-not-found)))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
    )
      ;; Create opportunity
      (map-set opportunities
        { opportunity-id: opportunity-id }
        {
          organization-id: org-id,
          title: title,
          description: description,
          required-skills: required-skills,
          location: location,
          start-date: start-date,
          end-date: end-date,
          max-volunteers: max-volunteers,
          current-volunteers: u0,
          hours-estimate: hours-estimate,
          category: category,
          is-active: true,
          created-at: stacks-block-height
        }
      )
      
      ;; Update organization stats
      (map-set organizations
        { org-id: org-id }
        (merge org-data { opportunities-created: (+ (get opportunities-created org-data) u1) })
      )
      
      ;; Update global counters
      (var-set next-opportunity-id (+ opportunity-id u1))
      (var-set total-opportunities-created (+ (var-get total-opportunities-created) u1))
      
      (ok opportunity-id)
    )
  )
)

;; Apply for a volunteer opportunity
(define-public (apply-for-opportunity (opportunity-id uint))
  (let (
    (volunteer-mapping (map-get? volunteer-address-to-id { address: tx-sender }))
    (opportunity (map-get? opportunities { opportunity-id: opportunity-id }))
  )
    (asserts! (is-some volunteer-mapping) err-not-found)
    (asserts! (is-some opportunity) err-not-found)
    
    (let (
      (volunteer-id (get volunteer-id (unwrap! volunteer-mapping err-not-found)))
      (opp-data (unwrap! opportunity err-not-found))
      (existing-assignment (map-get? volunteer-assignments 
        { volunteer-id: volunteer-id, opportunity-id: opportunity-id }))
    )
      (asserts! (is-none existing-assignment) err-already-registered)
      (asserts! (get is-active opp-data) err-not-found)
      (asserts! (< (get current-volunteers opp-data) (get max-volunteers opp-data)) err-opportunity-full)
      
      ;; Create application
      (map-set volunteer-assignments
        { volunteer-id: volunteer-id, opportunity-id: opportunity-id }
        {
          status: "pending",
          applied-at: stacks-block-height,
          approved-at: none,
          completed-at: none,
          hours-contributed: u0,
          feedback-rating: none,
          feedback-comment: none
        }
      )
      
      (ok true)
    )
  )
)

;; Approve volunteer application (organization only)
(define-public (approve-volunteer-application (volunteer-id uint) (opportunity-id uint))
  (let (
    (org-mapping (map-get? org-address-to-id { address: tx-sender }))
    (opportunity (map-get? opportunities { opportunity-id: opportunity-id }))
    (assignment (map-get? volunteer-assignments { volunteer-id: volunteer-id, opportunity-id: opportunity-id }))
  )
    (asserts! (is-some org-mapping) err-insufficient-privileges)
    (asserts! (is-some opportunity) err-not-found)
    (asserts! (is-some assignment) err-not-found)
    
    (let (
      (org-id (get org-id (unwrap! org-mapping err-not-found)))
      (opp-data (unwrap! opportunity err-not-found))
      (assignment-data (unwrap! assignment err-not-found))
    )
      (asserts! (is-eq (get organization-id opp-data) org-id) err-insufficient-privileges)
      (asserts! (is-eq (get status assignment-data) "pending") err-invalid-params)
      
      ;; Update assignment status
      (map-set volunteer-assignments
        { volunteer-id: volunteer-id, opportunity-id: opportunity-id }
        (merge assignment-data {
          status: "approved",
          approved-at: (some stacks-block-height)
        })
      )
      
      ;; Update opportunity current volunteers count
      (map-set opportunities
        { opportunity-id: opportunity-id }
        (merge opp-data {
          current-volunteers: (+ (get current-volunteers opp-data) u1)
        })
      )
      
      (ok true)
    )
  )
)

;; Complete volunteer assignment
(define-public (complete-assignment 
  (volunteer-id uint) 
  (opportunity-id uint) 
  (hours-contributed uint)
  (feedback-rating uint)
  (feedback-comment (string-ascii 500))
)
  (let (
    (org-mapping (map-get? org-address-to-id { address: tx-sender }))
    (opportunity (map-get? opportunities { opportunity-id: opportunity-id }))
    (assignment (map-get? volunteer-assignments { volunteer-id: volunteer-id, opportunity-id: opportunity-id }))
    (volunteer-data (map-get? volunteers { volunteer-id: volunteer-id }))
  )
    (asserts! (is-some org-mapping) err-insufficient-privileges)
    (asserts! (is-some opportunity) err-not-found)
    (asserts! (is-some assignment) err-not-found)
    (asserts! (is-some volunteer-data) err-not-found)
    (asserts! (<= feedback-rating u5) err-invalid-params)
    
    (let (
      (org-id (get org-id (unwrap! org-mapping err-not-found)))
      (opp-data (unwrap! opportunity err-not-found))
      (assignment-data (unwrap! assignment err-not-found))
      (vol-data (unwrap! volunteer-data err-not-found))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
    )
      (asserts! (is-eq (get organization-id opp-data) org-id) err-insufficient-privileges)
      (asserts! (is-eq (get status assignment-data) "approved") err-invalid-params)
      
      ;; Update assignment with completion data
      (map-set volunteer-assignments
        { volunteer-id: volunteer-id, opportunity-id: opportunity-id }
        (merge assignment-data {
          status: "completed",
          completed-at: (some stacks-block-height),
          hours-contributed: hours-contributed,
          feedback-rating: (some feedback-rating),
          feedback-comment: (some feedback-comment)
        })
      )
      
      ;; Update volunteer stats
      (map-set volunteers
        { volunteer-id: volunteer-id }
        (merge vol-data {
          total-hours: (+ (get total-hours vol-data) hours-contributed),
          opportunities-completed: (+ (get opportunities-completed vol-data) u1)
        })
      )
      
      ;; Update organization stats
      (map-set organizations
        { org-id: org-id }
        (merge org-data {
          total-volunteer-hours: (+ (get total-volunteer-hours org-data) hours-contributed)
        })
      )
      
      ;; Update global volunteer hours
      (var-set total-volunteer-hours (+ (var-get total-volunteer-hours) hours-contributed))
      
      (ok true)
    )
  )
)

;; read only functions
(define-read-only (get-volunteer (volunteer-id uint))
  (map-get? volunteers { volunteer-id: volunteer-id })
)

(define-read-only (get-organization (org-id uint))
  (map-get? organizations { org-id: org-id })
)

(define-read-only (get-opportunity (opportunity-id uint))
  (map-get? opportunities { opportunity-id: opportunity-id })
)

(define-read-only (get-volunteer-assignment (volunteer-id uint) (opportunity-id uint))
  (map-get? volunteer-assignments { volunteer-id: volunteer-id, opportunity-id: opportunity-id })
)

(define-read-only (get-volunteer-by-address (address principal))
  (match (map-get? volunteer-address-to-id { address: address })
    mapping (map-get? volunteers { volunteer-id: (get volunteer-id mapping) })
    none
  )
)

(define-read-only (get-organization-by-address (address principal))
  (match (map-get? org-address-to-id { address: address })
    mapping (map-get? organizations { org-id: (get org-id mapping) })
    none
  )
)

(define-read-only (get-skill-stats (skill (string-ascii 50)))
  (map-get? skill-stats { skill: skill })
)

(define-read-only (get-total-volunteer-hours)
  (var-get total-volunteer-hours)
)

(define-read-only (get-total-opportunities)
  (var-get total-opportunities-created)
)

(define-read-only (get-next-volunteer-id)
  (var-get next-volunteer-id)
)

(define-read-only (get-next-opportunity-id)
  (var-get next-opportunity-id)
)

(define-read-only (get-next-organization-id)
  (var-get next-organization-id)
)
