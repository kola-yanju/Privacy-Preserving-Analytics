;; Privacy-Preserving Analytics Smart Contract
;; Enables secure data collection and aggregated analytics while protecting individual privacy

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-invalid-data (err u102))
(define-constant err-not-found (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-data (err u105))
(define-constant err-invalid-threshold (err u106))
(define-constant err-invalid-principal (err u107))
(define-constant err-invalid-category (err u108))

;; Data Variables
(define-data-var min-aggregation-threshold uint u5)
(define-data-var total-data-points uint u0)
(define-data-var analytics-enabled bool true)

;; Data Maps
(define-map authorized-analysts principal bool)
(define-map data-categories 
  {category: (string-ascii 50)}
  {
    total-count: uint,
    sum-value: uint,
    min-value: uint,
    max-value: uint,
    enabled: bool
  }
)
(define-map user-contributions
  {user: principal, category: (string-ascii 50)}
  {count: uint, last-timestamp: uint}
)
(define-map category-metadata
  {category: (string-ascii 50)}
  {
    description: (string-utf8 200),
    created-at: uint,
    created-by: principal
  }
)
(define-map aggregated-results
  {category: (string-ascii 50), time-bucket: uint}
  {
    count: uint,
    avg-value: uint,
    computed-at: uint
  }
)

;; Private validation functions
(define-private (is-valid-principal (p principal))
  (not (is-eq p 'SP000000000000000000002Q6VF78))
)

(define-private (is-valid-category (cat (string-ascii 50)))
  (and (> (len cat) u0) (<= (len cat) u50))
)

(define-private (is-valid-description (desc (string-utf8 200)))
  (and (> (len desc) u0) (<= (len desc) u200))
)

;; Authorization Functions
(define-public (add-analyst (analyst principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-principal analyst) err-invalid-principal)
    (asserts! (not (is-eq analyst contract-owner)) err-invalid-principal)
    (ok (map-set authorized-analysts analyst true))
  )
)

(define-public (remove-analyst (analyst principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-principal analyst) err-invalid-principal)
    (ok (map-delete authorized-analysts analyst))
  )
)

(define-read-only (is-authorized-analyst (analyst principal))
  (default-to false (map-get? authorized-analysts analyst))
)

;; Configuration Functions
(define-public (set-aggregation-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> new-threshold u0) (<= new-threshold u1000)) err-invalid-threshold)
    (ok (var-set min-aggregation-threshold new-threshold))
  )
)

(define-public (toggle-analytics (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set analytics-enabled enabled)
    (ok enabled)
  )
)

;; Category Management
(define-public (create-category 
  (category (string-ascii 50))
  (description (string-utf8 200))
)
  (let ((existing (map-get? data-categories {category: category})))
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (is-valid-description description) err-invalid-data)
    (asserts! (is-none existing) err-already-exists)
    (map-set data-categories
      {category: category}
      {total-count: u0, sum-value: u0, min-value: u0, max-value: u0, enabled: true}
    )
    (map-set category-metadata
      {category: category}
      {description: description, created-at: block-height, created-by: tx-sender}
    )
    (ok true)
  )
)

(define-public (toggle-category (category (string-ascii 50)) (enabled bool))
  (let ((cat-data (unwrap! (map-get? data-categories {category: category}) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-category category) err-invalid-category)
    (ok (map-set data-categories
      {category: category}
      (merge cat-data {enabled: enabled})
    ))
  )
)

;; Data Submission (Privacy-Preserving)
(define-public (submit-data-point
  (category (string-ascii 50))
  (value uint)
)
  (let (
    (cat-data (unwrap! (map-get? data-categories {category: category}) err-not-found))
    (user-contrib (default-to 
      {count: u0, last-timestamp: u0}
      (map-get? user-contributions {user: tx-sender, category: category})
    ))
    (new-count (+ (get total-count cat-data) u1))
    (new-sum (+ (get sum-value cat-data) value))
  )
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (var-get analytics-enabled) err-unauthorized)
    (asserts! (get enabled cat-data) err-invalid-data)
    (asserts! (and (> value u0) (<= value u1000000000)) err-invalid-data)
    
    ;; Update category aggregates
    (map-set data-categories
      {category: category}
      {
        total-count: new-count,
        sum-value: new-sum,
        min-value: (if (is-eq (get total-count cat-data) u0)
          value
          (if (< value (get min-value cat-data)) value (get min-value cat-data))
        ),
        max-value: (if (> value (get max-value cat-data)) value (get max-value cat-data)),
        enabled: true
      }
    )
    
    ;; Update user contribution tracking (doesn't store actual values)
    (map-set user-contributions
      {user: tx-sender, category: category}
      {count: (+ (get count user-contrib) u1), last-timestamp: block-height}
    )
    
    ;; Increment global counter
    (var-set total-data-points (+ (var-get total-data-points) u1))
    (ok true)
  )
)

;; Aggregated Analytics (Read-Only, Privacy-Preserving)
(define-read-only (get-category-stats (category (string-ascii 50)))
  (let (
    (cat-data (unwrap! (map-get? data-categories {category: category}) err-not-found))
    (count (get total-count cat-data))
  )
    (asserts! (is-valid-category category) err-invalid-category)
    (if (>= count (var-get min-aggregation-threshold))
      (ok {
        count: count,
        average: (if (> count u0) (/ (get sum-value cat-data) count) u0),
        min: (get min-value cat-data),
        max: (get max-value cat-data)
      })
      err-insufficient-data
    )
  )
)

(define-read-only (get-user-contribution-count 
  (user principal)
  (category (string-ascii 50))
)
  (begin
    (asserts! (is-valid-principal user) err-invalid-principal)
    (asserts! (is-valid-category category) err-invalid-category)
    (ok (default-to
      {count: u0, last-timestamp: u0}
      (map-get? user-contributions {user: user, category: category})
    ))
  )
)

;; Analyst Functions
(define-public (compute-time-bucket-aggregate
  (category (string-ascii 50))
  (time-bucket uint)
)
  (let (
    (cat-data (unwrap! (map-get? data-categories {category: category}) err-not-found))
    (count (get total-count cat-data))
  )
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (> time-bucket u0) err-invalid-data)
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-analyst tx-sender)) err-unauthorized)
    (asserts! (>= count (var-get min-aggregation-threshold)) err-insufficient-data)
    
    (ok (map-set aggregated-results
      {category: category, time-bucket: time-bucket}
      {
        count: count,
        avg-value: (/ (get sum-value cat-data) count),
        computed-at: block-height
      }
    ))
  )
)

(define-read-only (get-aggregated-result
  (category (string-ascii 50))
  (time-bucket uint)
)
  (begin
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (> time-bucket u0) err-invalid-data)
    (ok (map-get? aggregated-results {category: category, time-bucket: time-bucket}))
  )
)

;; Utility Read-Only Functions
(define-read-only (get-category-metadata (category (string-ascii 50)))
  (begin
    (asserts! (is-valid-category category) err-invalid-category)
    (ok (map-get? category-metadata {category: category}))
  )
)

(define-read-only (get-total-data-points)
  (ok (var-get total-data-points))
)

(define-read-only (get-min-threshold)
  (ok (var-get min-aggregation-threshold))
)

(define-read-only (is-analytics-enabled)
  (ok (var-get analytics-enabled))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; Privacy-preserving range query
(define-read-only (check-value-in-range
  (category (string-ascii 50))
  (min-range uint)
  (max-range uint)
)
  (let ((cat-data (unwrap! (map-get? data-categories {category: category}) err-not-found)))
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (<= min-range max-range) err-invalid-data)
    (asserts! (>= (get total-count cat-data) (var-get min-aggregation-threshold)) err-insufficient-data)
    (ok {
      has-values-in-range: (and 
        (<= (get min-value cat-data) max-range)
        (>= (get max-value cat-data) min-range)
      ),
      total-count: (get total-count cat-data)
    })
  )
)