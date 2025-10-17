;; title: neighborhood-organizing-system
;; version: 1.0.0
;; summary: Coordinate community events, advocacy campaigns, and local issue resolution
;; description: A comprehensive system for organizing neighborhood activities and tracking community engagement

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-params (err u202))
(define-constant err-already-registered (err u203))
(define-constant err-insufficient-privileges (err u204))
(define-constant err-event-full (err u205))
(define-constant err-unauthorized (err u206))
(define-constant err-event-past (err u207))

;; data vars
(define-data-var next-event-id uint u1)
(define-data-var next-campaign-id uint u1)
(define-data-var next-issue-id uint u1)
(define-data-var next-organizer-id uint u1)
(define-data-var total-events-created uint u0)
(define-data-var total-participants uint u0)
(define-data-var total-issues-resolved uint u0)

;; data maps
;; Community organizer profiles
(define-map organizers
  { organizer-id: uint }
  {
    address: principal,
    name: (string-ascii 100),
    neighborhood: (string-ascii 100),
    bio: (string-ascii 500),
    expertise-areas: (list 5 (string-ascii 50)),
    events-organized: uint,
    campaigns-led: uint,
    issues-resolved: uint,
    reputation-score: uint,
    is-verified: bool,
    joined-at: uint
  }
)

;; Community events (block parties, cleanups, meetings)
(define-map community-events
  { event-id: uint }
  {
    organizer-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    event-type: (string-ascii 50),
    location: (string-ascii 200),
    neighborhood: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    max-participants: uint,
    current-participants: uint,
    required-resources: (list 10 (string-ascii 100)),
    contact-info: (string-ascii 200),
    is-active: bool,
    is-completed: bool,
    created-at: uint
  }
)

;; Advocacy campaigns for community issues
(define-map advocacy-campaigns
  { campaign-id: uint }
  {
    organizer-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-audience: (string-ascii 200),
    goals: (list 5 (string-ascii 200)),
    neighborhood: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    supporters-count: uint,
    actions-taken: uint,
    status: (string-ascii 20),
    priority-level: uint,
    created-at: uint
  }
)

;; Local issues that need resolution
(define-map community-issues
  { issue-id: uint }
  {
    reporter-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    category: (string-ascii 50),
    location: (string-ascii 200),
    neighborhood: (string-ascii 100),
    severity: uint,
    status: (string-ascii 20),
    votes-count: uint,
    assigned-organizer: (optional uint),
    resolution-notes: (optional (string-ascii 500)),
    reported-at: uint,
    resolved-at: (optional uint)
  }
)

;; Event participation tracking
(define-map event-participants
  { event-id: uint, participant: principal }
  {
    registered-at: uint,
    attended: bool,
    feedback-rating: (optional uint),
    feedback-comment: (optional (string-ascii 300))
  }
)

;; Campaign support tracking
(define-map campaign-supporters
  { campaign-id: uint, supporter: principal }
  {
    supported-at: uint,
    contribution-type: (string-ascii 100),
    involvement-level: uint
  }
)

;; Issue voting system
(define-map issue-votes
  { issue-id: uint, voter: principal }
  {
    vote-weight: uint,
    voted-at: uint
  }
)

;; Map addresses to organizer IDs
(define-map organizer-address-to-id
  { address: principal }
  { organizer-id: uint }
)

;; Neighborhood statistics
(define-map neighborhood-stats
  { neighborhood: (string-ascii 100) }
  {
    total-events: uint,
    total-campaigns: uint,
    total-issues: uint,
    active-organizers: uint,
    engagement-score: uint
  }
)

;; Issue category tracking
(define-map issue-category-stats
  { category: (string-ascii 50) }
  {
    total-reported: uint,
    resolved-count: uint,
    average-resolution-time: uint
  }
)

;; private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (update-neighborhood-stats (neighborhood (string-ascii 100)) (stat-type (string-ascii 20)))
  (let (
    (current-stats (default-to 
      { total-events: u0, total-campaigns: u0, total-issues: u0, active-organizers: u0, engagement-score: u0 }
      (map-get? neighborhood-stats { neighborhood: neighborhood })
    ))
  )
    (if (is-eq stat-type "event")
      (map-set neighborhood-stats
        { neighborhood: neighborhood }
        (merge current-stats { total-events: (+ (get total-events current-stats) u1) })
      )
      (if (is-eq stat-type "campaign")
        (map-set neighborhood-stats
          { neighborhood: neighborhood }
          (merge current-stats { total-campaigns: (+ (get total-campaigns current-stats) u1) })
        )
        (if (is-eq stat-type "issue")
          (map-set neighborhood-stats
            { neighborhood: neighborhood }
            (merge current-stats { total-issues: (+ (get total-issues current-stats) u1) })
          )
          false
        )
      )
    )
  )
)

(define-private (calculate-engagement-score (events uint) (campaigns uint) (issues-resolved uint))
  (+ (* events u2) (* campaigns u3) (* issues-resolved u5))
)

(define-private (validate-date-range (start-date uint) (end-date uint))
  (and (> start-date stacks-block-height) (> end-date start-date))
)

(define-private (is-organizer (address principal))
  (is-some (map-get? organizer-address-to-id { address: address }))
)

;; public functions

;; Register as a community organizer
(define-public (register-organizer
  (name (string-ascii 100))
  (neighborhood (string-ascii 100))
  (bio (string-ascii 500))
  (expertise-areas (list 5 (string-ascii 50)))
)
  (let (
    (organizer-id (var-get next-organizer-id))
    (existing-organizer (map-get? organizer-address-to-id { address: tx-sender }))
  )
    (asserts! (is-none existing-organizer) err-already-registered)
    (asserts! (> (len name) u0) err-invalid-params)
    (asserts! (> (len neighborhood) u0) err-invalid-params)
    
    ;; Create organizer profile
    (map-set organizers
      { organizer-id: organizer-id }
      {
        address: tx-sender,
        name: name,
        neighborhood: neighborhood,
        bio: bio,
        expertise-areas: expertise-areas,
        events-organized: u0,
        campaigns-led: u0,
        issues-resolved: u0,
        reputation-score: u100,
        is-verified: false,
        joined-at: stacks-block-height
      }
    )
    
    ;; Create address to ID mapping
    (map-set organizer-address-to-id
      { address: tx-sender }
      { organizer-id: organizer-id }
    )
    
    ;; Update neighborhood stats
    (update-neighborhood-stats neighborhood "organizer")
    
    ;; Increment organizer ID counter
    (var-set next-organizer-id (+ organizer-id u1))
    
    (ok organizer-id)
  )
)

;; Create a community event
(define-public (create-community-event
  (title (string-ascii 100))
  (description (string-ascii 500))
  (event-type (string-ascii 50))
  (location (string-ascii 200))
  (neighborhood (string-ascii 100))
  (start-date uint)
  (end-date uint)
  (max-participants uint)
  (required-resources (list 10 (string-ascii 100)))
  (contact-info (string-ascii 200))
)
  (let (
    (event-id (var-get next-event-id))
    (organizer-mapping (map-get? organizer-address-to-id { address: tx-sender }))
  )
    (asserts! (is-some organizer-mapping) err-unauthorized)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (validate-date-range start-date end-date) err-invalid-params)
    (asserts! (> max-participants u0) err-invalid-params)
    
    (let (
      (organizer-id (get organizer-id (unwrap! organizer-mapping err-not-found)))
      (organizer-data (unwrap! (map-get? organizers { organizer-id: organizer-id }) err-not-found))
    )
      ;; Create event
      (map-set community-events
        { event-id: event-id }
        {
          organizer-id: organizer-id,
          title: title,
          description: description,
          event-type: event-type,
          location: location,
          neighborhood: neighborhood,
          start-date: start-date,
          end-date: end-date,
          max-participants: max-participants,
          current-participants: u0,
          required-resources: required-resources,
          contact-info: contact-info,
          is-active: true,
          is-completed: false,
          created-at: stacks-block-height
        }
      )
      
      ;; Update organizer stats
      (map-set organizers
        { organizer-id: organizer-id }
        (merge organizer-data { events-organized: (+ (get events-organized organizer-data) u1) })
      )
      
      ;; Update neighborhood and global stats
      (update-neighborhood-stats neighborhood "event")
      (var-set next-event-id (+ event-id u1))
      (var-set total-events-created (+ (var-get total-events-created) u1))
      
      (ok event-id)
    )
  )
)

;; Start an advocacy campaign
(define-public (start-advocacy-campaign
  (title (string-ascii 100))
  (description (string-ascii 500))
  (target-audience (string-ascii 200))
  (goals (list 5 (string-ascii 200)))
  (neighborhood (string-ascii 100))
  (start-date uint)
  (end-date uint)
  (priority-level uint)
)
  (let (
    (campaign-id (var-get next-campaign-id))
    (organizer-mapping (map-get? organizer-address-to-id { address: tx-sender }))
  )
    (asserts! (is-some organizer-mapping) err-unauthorized)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (validate-date-range start-date end-date) err-invalid-params)
    (asserts! (<= priority-level u5) err-invalid-params)
    
    (let (
      (organizer-id (get organizer-id (unwrap! organizer-mapping err-not-found)))
      (organizer-data (unwrap! (map-get? organizers { organizer-id: organizer-id }) err-not-found))
    )
      ;; Create campaign
      (map-set advocacy-campaigns
        { campaign-id: campaign-id }
        {
          organizer-id: organizer-id,
          title: title,
          description: description,
          target-audience: target-audience,
          goals: goals,
          neighborhood: neighborhood,
          start-date: start-date,
          end-date: end-date,
          supporters-count: u0,
          actions-taken: u0,
          status: "active",
          priority-level: priority-level,
          created-at: stacks-block-height
        }
      )
      
      ;; Update organizer stats
      (map-set organizers
        { organizer-id: organizer-id }
        (merge organizer-data { campaigns-led: (+ (get campaigns-led organizer-data) u1) })
      )
      
      ;; Update neighborhood stats
      (update-neighborhood-stats neighborhood "campaign")
      (var-set next-campaign-id (+ campaign-id u1))
      
      (ok campaign-id)
    )
  )
)

;; Report a community issue
(define-public (report-community-issue
  (title (string-ascii 100))
  (description (string-ascii 500))
  (category (string-ascii 50))
  (location (string-ascii 200))
  (neighborhood (string-ascii 100))
  (severity uint)
)
  (let (
    (issue-id (var-get next-issue-id))
    (organizer-mapping (map-get? organizer-address-to-id { address: tx-sender }))
  )
    (asserts! (is-some organizer-mapping) err-unauthorized)
    (asserts! (> (len title) u0) err-invalid-params)
    (asserts! (<= severity u5) err-invalid-params)
    
    (let (
      (reporter-id (get organizer-id (unwrap! organizer-mapping err-not-found)))
    )
      ;; Create issue report
      (map-set community-issues
        { issue-id: issue-id }
        {
          reporter-id: reporter-id,
          title: title,
          description: description,
          category: category,
          location: location,
          neighborhood: neighborhood,
          severity: severity,
          status: "open",
          votes-count: u0,
          assigned-organizer: none,
          resolution-notes: none,
          reported-at: stacks-block-height,
          resolved-at: none
        }
      )
      
      ;; Update category statistics
      (let (
        (current-category-stats (default-to 
          { total-reported: u0, resolved-count: u0, average-resolution-time: u0 }
          (map-get? issue-category-stats { category: category })
        ))
      )
        (map-set issue-category-stats
          { category: category }
          (merge current-category-stats { total-reported: (+ (get total-reported current-category-stats) u1) })
        )
      )
      
      ;; Update neighborhood stats
      (update-neighborhood-stats neighborhood "issue")
      (var-set next-issue-id (+ issue-id u1))
      
      (ok issue-id)
    )
  )
)

;; Register for a community event
(define-public (register-for-event (event-id uint))
  (let (
    (event-data (map-get? community-events { event-id: event-id }))
    (existing-registration (map-get? event-participants { event-id: event-id, participant: tx-sender }))
  )
    (asserts! (is-some event-data) err-not-found)
    (asserts! (is-none existing-registration) err-already-registered)
    
    (let (
      (event-info (unwrap! event-data err-not-found))
    )
      (asserts! (get is-active event-info) err-event-past)
      (asserts! (< (get current-participants event-info) (get max-participants event-info)) err-event-full)
      (asserts! (> (get start-date event-info) stacks-block-height) err-event-past)
      
      ;; Register participant
      (map-set event-participants
        { event-id: event-id, participant: tx-sender }
        {
          registered-at: stacks-block-height,
          attended: false,
          feedback-rating: none,
          feedback-comment: none
        }
      )
      
      ;; Update event participant count
      (map-set community-events
        { event-id: event-id }
        (merge event-info {
          current-participants: (+ (get current-participants event-info) u1)
        })
      )
      
      ;; Update global participant count
      (var-set total-participants (+ (var-get total-participants) u1))
      
      (ok true)
    )
  )
)

;; Support an advocacy campaign
(define-public (support-campaign 
  (campaign-id uint) 
  (contribution-type (string-ascii 100))
  (involvement-level uint)
)
  (let (
    (campaign-data (map-get? advocacy-campaigns { campaign-id: campaign-id }))
    (existing-support (map-get? campaign-supporters { campaign-id: campaign-id, supporter: tx-sender }))
  )
    (asserts! (is-some campaign-data) err-not-found)
    (asserts! (is-none existing-support) err-already-registered)
    (asserts! (<= involvement-level u5) err-invalid-params)
    
    (let (
      (campaign-info (unwrap! campaign-data err-not-found))
    )
      (asserts! (is-eq (get status campaign-info) "active") err-invalid-params)
      
      ;; Record support
      (map-set campaign-supporters
        { campaign-id: campaign-id, supporter: tx-sender }
        {
          supported-at: stacks-block-height,
          contribution-type: contribution-type,
          involvement-level: involvement-level
        }
      )
      
      ;; Update campaign supporter count
      (map-set advocacy-campaigns
        { campaign-id: campaign-id }
        (merge campaign-info {
          supporters-count: (+ (get supporters-count campaign-info) u1)
        })
      )
      
      (ok true)
    )
  )
)

;; Vote on a community issue
(define-public (vote-on-issue (issue-id uint) (vote-weight uint))
  (let (
    (issue-data (map-get? community-issues { issue-id: issue-id }))
    (existing-vote (map-get? issue-votes { issue-id: issue-id, voter: tx-sender }))
  )
    (asserts! (is-some issue-data) err-not-found)
    (asserts! (is-none existing-vote) err-already-registered)
    (asserts! (<= vote-weight u5) err-invalid-params)
    
    (let (
      (issue-info (unwrap! issue-data err-not-found))
    )
      (asserts! (is-eq (get status issue-info) "open") err-invalid-params)
      
      ;; Record vote
      (map-set issue-votes
        { issue-id: issue-id, voter: tx-sender }
        {
          vote-weight: vote-weight,
          voted-at: stacks-block-height
        }
      )
      
      ;; Update issue vote count
      (map-set community-issues
        { issue-id: issue-id }
        (merge issue-info {
          votes-count: (+ (get votes-count issue-info) vote-weight)
        })
      )
      
      (ok true)
    )
  )
)

;; read only functions
(define-read-only (get-organizer (organizer-id uint))
  (map-get? organizers { organizer-id: organizer-id })
)

(define-read-only (get-community-event (event-id uint))
  (map-get? community-events { event-id: event-id })
)

(define-read-only (get-advocacy-campaign (campaign-id uint))
  (map-get? advocacy-campaigns { campaign-id: campaign-id })
)

(define-read-only (get-community-issue (issue-id uint))
  (map-get? community-issues { issue-id: issue-id })
)

(define-read-only (get-event-participation (event-id uint) (participant principal))
  (map-get? event-participants { event-id: event-id, participant: participant })
)

(define-read-only (get-campaign-support (campaign-id uint) (supporter principal))
  (map-get? campaign-supporters { campaign-id: campaign-id, supporter: supporter })
)

(define-read-only (get-issue-vote (issue-id uint) (voter principal))
  (map-get? issue-votes { issue-id: issue-id, voter: voter })
)

(define-read-only (get-organizer-by-address (address principal))
  (match (map-get? organizer-address-to-id { address: address })
    mapping (map-get? organizers { organizer-id: (get organizer-id mapping) })
    none
  )
)

(define-read-only (get-neighborhood-stats (neighborhood (string-ascii 100)))
  (map-get? neighborhood-stats { neighborhood: neighborhood })
)

(define-read-only (get-issue-category-stats (category (string-ascii 50)))
  (map-get? issue-category-stats { category: category })
)

(define-read-only (get-total-events)
  (var-get total-events-created)
)

(define-read-only (get-total-participants)
  (var-get total-participants)
)

(define-read-only (get-total-issues-resolved)
  (var-get total-issues-resolved)
)

(define-read-only (get-next-event-id)
  (var-get next-event-id)
)

(define-read-only (get-next-campaign-id)
  (var-get next-campaign-id)
)

(define-read-only (get-next-issue-id)
  (var-get next-issue-id)
)

(define-read-only (get-next-organizer-id)
  (var-get next-organizer-id)
)
