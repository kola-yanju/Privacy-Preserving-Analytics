# Privacy-Preserving Analytics Smart Contract

A Clarity smart contract that enables organizations to collect and analyze data while protecting individual privacy through aggregation and access controls.

## Overview

This contract implements k-anonymity principles by storing only aggregated statistics (sum, count, min, max) and requiring a minimum threshold of data points before revealing any analytics. Individual data values are never stored or retrievable, ensuring complete privacy for contributors.

## Key Features

### 🔒 Privacy Protection
- **No Individual Data Storage**: Only aggregated statistics are maintained
- **K-Anonymity Enforcement**: Configurable minimum data points required before statistics are revealed
- **Anonymous Contributions**: User contributions are tracked by count only, not values
- **Aggregation-Only Queries**: All analytics operate on aggregate data

### 👥 Access Control
- **Owner Administration**: Contract owner manages analysts and system configuration
- **Authorized Analysts**: Special role for computing time-bucket aggregations
- **Category-Level Controls**: Enable/disable data collection per category

### 📊 Analytics Capabilities
- **Descriptive Statistics**: Get count, average, min, and max for categories
- **Time-Bucket Aggregations**: Compute trend analysis over time periods
- **Range Queries**: Check if values exist within ranges (privacy-preserved)
- **Contribution Tracking**: Monitor user participation without exposing data

## Contract Functions

### Administrative Functions

#### `add-analyst (analyst principal)`
Authorize an analyst to compute aggregations.
- **Access**: Owner only
- **Returns**: `(ok true)` on success

#### `remove-analyst (analyst principal)`
Remove analyst authorization.
- **Access**: Owner only
- **Returns**: `(ok true)` on success

#### `set-aggregation-threshold (new-threshold uint)`
Set minimum data points required for statistics (1-1000).
- **Access**: Owner only
- **Default**: 5 data points
- **Returns**: `(ok true)` on success

#### `toggle-analytics (enabled bool)`
Enable or disable the entire analytics system.
- **Access**: Owner only
- **Returns**: `(ok bool)` with new state

### Category Management

#### `create-category (category string-ascii-50, description string-utf8-200)`
Create a new data category for collection.
- **Access**: Public
- **Validation**: Category must be unique and 1-50 characters
- **Returns**: `(ok true)` on success

#### `toggle-category (category string-ascii-50, enabled bool)`
Enable or disable a specific category.
- **Access**: Owner only
- **Returns**: `(ok true)` on success

### Data Collection

#### `submit-data-point (category string-ascii-50, value uint)`
Submit a data point to a category (anonymous).
- **Access**: Public (when analytics enabled)
- **Validation**: Value must be 1-1,000,000,000
- **Privacy**: Only aggregates are updated, individual values not stored
- **Returns**: `(ok true)` on success

### Analytics (Read-Only)

#### `get-category-stats (category string-ascii-50)`
Retrieve aggregated statistics for a category.
- **Returns**: `{count, average, min, max}` if threshold met
- **Privacy**: Fails with `err-insufficient-data` if below threshold

#### `get-user-contribution-count (user principal, category string-ascii-50)`
Check how many times a user contributed to a category.
- **Returns**: `{count, last-timestamp}`
- **Privacy**: Does not reveal actual values submitted

#### `compute-time-bucket-aggregate (category string-ascii-50, time-bucket uint)`
Store a computed aggregate for a time period (analysts only).
- **Access**: Owner or authorized analysts
- **Returns**: `(ok true)` on success

#### `get-aggregated-result (category string-ascii-50, time-bucket uint)`
Retrieve a previously computed time-bucket aggregate.
- **Returns**: Optional `{count, avg-value, computed-at}`

#### `check-value-in-range (category string-ascii-50, min-range uint, max-range uint)`
Check if any values in a category fall within a range (privacy-preserved).
- **Returns**: `{has-values-in-range: bool, total-count: uint}`
- **Privacy**: Only reveals boolean result, not specific values

### Utility Functions

- `get-total-data-points()` - Total submissions across all categories
- `get-min-threshold()` - Current aggregation threshold
- `is-analytics-enabled()` - System status
- `get-contract-owner()` - Contract owner address
- `get-category-metadata(category)` - Category description and metadata
- `is-authorized-analyst(analyst)` - Check analyst authorization

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | `err-owner-only` | Function requires owner privileges |
| u101 | `err-unauthorized` | Unauthorized access attempt |
| u102 | `err-invalid-data` | Invalid input data provided |
| u103 | `err-not-found` | Category or resource not found |
| u104 | `err-already-exists` | Category already exists |
| u105 | `err-insufficient-data` | Below minimum threshold for statistics |
| u106 | `err-invalid-threshold` | Invalid threshold value |
| u107 | `err-invalid-principal` | Invalid principal address |
| u108 | `err-invalid-category` | Invalid category format |

## Usage Examples

### Setting Up Categories
```clarity
;; Create a survey category
(contract-call? .privacy-analytics create-category "customer-satisfaction" u"Monthly customer satisfaction scores 1-10")

;; Create a metrics category
(contract-call? .privacy-analytics create-category "response-time" u"API response times in milliseconds")
```

### Submitting Data
```clarity
;; Users submit data anonymously
(contract-call? .privacy-analytics submit-data-point "customer-satisfaction" u8)
(contract-call? .privacy-analytics submit-data-point "response-time" u245)
```

### Retrieving Analytics
```clarity
;; Get statistics (only works after threshold is met)
(contract-call? .privacy-analytics get-category-stats "customer-satisfaction")
;; Returns: (ok {count: u10, average: u7, min: u3, max: u10})

;; Check if values exist in range
(contract-call? .privacy-analytics check-value-in-range "response-time" u200 u300)
;; Returns: (ok {has-values-in-range: true, total-count: u15})
```

### Administrative Tasks
```clarity
;; Add an analyst
(contract-call? .privacy-analytics add-analyst 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Adjust privacy threshold
(contract-call? .privacy-analytics set-aggregation-threshold u10)

;; Disable a category
(contract-call? .privacy-analytics toggle-category "old-survey" false)
```

## Privacy Guarantees

1. **No Value Reconstruction**: Individual data points cannot be reverse-engineered from aggregates
2. **Minimum Anonymity Set**: Statistics only available when ≥ threshold contributions exist
3. **No Timing Attacks**: User contribution times tracked but not linked to specific values
4. **No Query-Based Attacks**: Range queries only return boolean results with total counts

## Security Considerations

- **Threshold Configuration**: Set appropriate thresholds based on sensitivity (higher = more privacy)
- **Category Design**: Group similar data types to ensure adequate contribution volume
- **Analyst Trust**: Only authorize trusted analysts as they can compute custom aggregations
- **Value Bounds**: Contract enforces maximum value of 1 billion to prevent overflow attacks

## Deployment

1. Deploy contract to Stacks blockchain
2. Configure initial aggregation threshold via `set-aggregation-threshold`
3. Create data categories using `create-category`
4. Add authorized analysts if needed with `add-analyst`
5. Begin accepting data submissions

