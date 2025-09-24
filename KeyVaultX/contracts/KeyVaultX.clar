;; KeyVaultX - Decentralized Digital Security Network Protocol
;; A sophisticated smart contract system for managing lockdown protocols 
;; and resource allocation in cybersecurity operations on the Stacks blockchain

;; Error codes
(define-constant ERR-ACCESS-DENIED (err u100))
(define-constant ERR-NETWORK-ALREADY-ACTIVE (err u101))
(define-constant ERR-NETWORK-NOT-FOUND (err u102))
(define-constant ERR-INVALID-ANALYST (err u103))
(define-constant ERR-LOCKDOWN-INITIATED (err u104))
(define-constant ERR-INSUFFICIENT-BANDWIDTH (err u105))
(define-constant ERR-INVALID-SCAN-DURATION (err u106))
(define-constant ERR-ZERO-ALLOCATION (err u107))
(define-constant ERR-INVALID-ADMIN (err u108))
(define-constant ERR-INVALID-TOOL-TYPE (err u109))
(define-constant ERR-INVALID-SCAN-LOG (err u110))
(define-constant ERR-INVALID-ALLOCATION-RATIO (err u111))

;; Constants for validation
(define-constant VALID-TOOL-TYPES (list 
    "FIREWALL-RULES"
    "SCANNING-TOOLS"
    "ENCRYPTION-KIT"
    "MONITOR-ARRAYS"
    "BACKUP-SYSTEMS"
    "THREAT-DATA"
))

(define-constant MAX-ALLOCATION-RATIO u100)
(define-constant MIN-ALLOCATION-RATIO u1)
(define-constant MAX-SCAN-DURATION u31536000) ;; 365 days in seconds
(define-constant MIN-SCAN-DURATION u2592000) ;; 30 days in seconds

;; Data Maps - Core storage structures for CyberVault operations
(define-map cybervault-networks
    principal
    {
        scanning: bool,
        network-admin: principal,
        last-lockdown-check: uint,
        lockdown-initiated: bool,
        total-allocations: uint
    }
)

(define-map cybervault-analysts
    { network-leader: principal, analyst: principal }
    {
        bandwidth-allocation: uint,
        tool-type: (string-ascii 13),
        scan-log: (optional (string-utf8 256))
    }
)

(define-map cybervault-leader-metrics
    principal
    {
        last-server-contact: uint,
        scan-rotation: uint
    }
)

;; Define data variables
(define-data-var cyber-rescue principal tx-sender)
(define-data-var minimum-scan-rotation uint MIN-SCAN-DURATION)
(define-data-var maximum-scan-rotation uint MAX-SCAN-DURATION)

;; Private validation functions
(define-private (validate-scan-log (log (optional (string-utf8 256))))
    (match log
        scan-entry (and 
            (is-some log)
            (< (len scan-entry) u256)
            (> (len scan-entry) u0)
            (not (is-eq scan-entry u""))
        )
        true
    )
)

(define-private (validate-tool-type (tool (string-ascii 13)))
    (and
        (not (is-eq tool ""))
        (is-some (index-of VALID-TOOL-TYPES tool))
    )
)

(define-private (validate-allocation-ratio (allocation uint))
    (and 
        (>= allocation MIN-ALLOCATION-RATIO)
        (<= allocation MAX-ALLOCATION-RATIO)
    )
)

(define-private (validate-scan-duration (scan uint))
    (and 
        (>= scan MIN-SCAN-DURATION)
        (<= scan MAX-SCAN-DURATION)
        (> scan u0)
    )
)

(define-private (sanitize-log (input (string-utf8 256)))
    (let 
        (
            (default-log u"INVALID")
        )
        (if (> (len input) u0)
            input
            default-log
        )
    )
)

(define-private (sanitize-scan (scan uint))
    (if (and (>= scan MIN-SCAN-DURATION) (<= scan MAX-SCAN-DURATION))
        scan
        MIN-SCAN-DURATION
    )
)

(define-private (sanitize-allocation (allocation uint))
    (if (and (>= allocation MIN-ALLOCATION-RATIO) (<= allocation MAX-ALLOCATION-RATIO))
        allocation
        MIN-ALLOCATION-RATIO
    )
)

;; Public functions - Core CyberVault functionality

;; Launch new network security with CyberVault protocol
(define-public (launch-network (network-admin principal))
    (let
        (
            (leader tx-sender)
        )
        (asserts! (not (is-eq network-admin leader)) ERR-INVALID-ADMIN)
        (asserts! (is-none (map-get? cybervault-networks leader)) ERR-NETWORK-ALREADY-ACTIVE)
        (ok (map-set cybervault-networks
            leader
            {
                scanning: true,
                network-admin: network-admin,
                last-lockdown-check: block-height,
                lockdown-initiated: false,
                total-allocations: u0
            }
        ))
    )
)

;; Assign network analyst with comprehensive input validation
(define-public (assign-analyst (analyst principal) (allocation uint) (tool (string-ascii 13)) (log (optional (string-utf8 256))))
    (let
        (
            (leader tx-sender)
            (network-data (unwrap! (map-get? cybervault-networks leader) ERR-NETWORK-NOT-FOUND))
            (current-analyst-data (map-get? cybervault-analysts { network-leader: leader, analyst: analyst }))
            (current-allocation (default-to u0 (get bandwidth-allocation current-analyst-data)))
            (sanitized-allocation (sanitize-allocation allocation))
            (is-valid-allocation (validate-allocation-ratio sanitized-allocation))
        )
        (asserts! (not (is-eq analyst leader)) ERR-INVALID-ANALYST)
        (asserts! (not (get lockdown-initiated network-data)) ERR-LOCKDOWN-INITIATED)
        (asserts! is-valid-allocation ERR-ZERO-ALLOCATION)
        (asserts! (validate-tool-type tool) ERR-INVALID-TOOL-TYPE)
        (asserts! (validate-scan-log log) ERR-INVALID-SCAN-LOG)
        (asserts! (<= (- (+ (get total-allocations network-data) sanitized-allocation) current-allocation) MAX-ALLOCATION-RATIO) ERR-INVALID-ALLOCATION-RATIO)
        
        ;; Update total allocations in network
        (map-set cybervault-networks
            leader
            (merge network-data { 
                total-allocations: (- (+ (get total-allocations network-data) sanitized-allocation) current-allocation), 
                last-lockdown-check: block-height
            })
        )
        
        ;; Set analyst data
        (ok (map-set cybervault-analysts
            { network-leader: leader, analyst: analyst }
            {
                bandwidth-allocation: sanitized-allocation,
                tool-type: tool,
                scan-log: log
            }
        ))
    )
)

;; Submit server contact report with enhanced rotation validation
(define-public (submit-server-report (optional-rotation (optional uint)))
    (let
        (
            (leader tx-sender)
            (current-time block-height)
            (raw-rotation (match optional-rotation
                rotation rotation
                (var-get minimum-scan-rotation)
            ))
            (sanitized-rotation (sanitize-scan raw-rotation))
        )
        (asserts! (validate-scan-duration sanitized-rotation) ERR-INVALID-SCAN-DURATION)
        
        (ok (map-set cybervault-leader-metrics
            leader
            {
                last-server-contact: current-time,
                scan-rotation: sanitized-rotation
            }
        ))
    )
)

;; Execute CyberVault lockdown protocol
(define-public (execute-lockdown-protocol (network-leader principal))
    (let
        (
            (admin tx-sender)
            (network-data (unwrap! (map-get? cybervault-networks network-leader) ERR-NETWORK-NOT-FOUND))
            (metrics-data (unwrap! (map-get? cybervault-leader-metrics network-leader) ERR-NETWORK-NOT-FOUND))
        )
        (asserts! (is-eq admin (get network-admin network-data)) ERR-ACCESS-DENIED)
        (asserts! (get scanning network-data) ERR-ACCESS-DENIED)
        (asserts! (not (get lockdown-initiated network-data)) ERR-LOCKDOWN-INITIATED)
        (asserts! (> block-height (+ (get last-server-contact metrics-data) (get scan-rotation metrics-data))) ERR-ACCESS-DENIED)
        (asserts! (> (get total-allocations network-data) u0) ERR-INVALID-ANALYST)
        
        (ok (map-set cybervault-networks
            network-leader
            (merge network-data { 
                lockdown-initiated: true,
                scanning: false,
                last-lockdown-check: block-height
            })
        ))
    )
)

;; Shutdown network from CyberVault system
(define-public (shutdown-network)
    (let
        (
            (leader tx-sender)
            (network-data (unwrap! (map-get? cybervault-networks leader) ERR-NETWORK-NOT-FOUND))
        )
        (asserts! (not (get lockdown-initiated network-data)) ERR-LOCKDOWN-INITIATED)
        (ok (map-set cybervault-networks
            leader
            (merge network-data { 
                scanning: false,
                last-lockdown-check: block-height
            })
        ))
    )
)

;; Update network admin in CyberVault system
(define-public (update-network-admin (new-admin principal))
    (let
        (
            (leader tx-sender)
            (network-data (unwrap! (map-get? cybervault-networks leader) ERR-NETWORK-NOT-FOUND))
        )
        (asserts! (not (is-eq new-admin leader)) ERR-INVALID-ADMIN)
        (asserts! (not (get lockdown-initiated network-data)) ERR-LOCKDOWN-INITIATED)
        (ok (map-set cybervault-networks
            leader
            (merge network-data { 
                network-admin: new-admin,
                last-lockdown-check: block-height
            })
        ))
    )
)

;; Read-only functions - CyberVault data access

;; Get network details from CyberVault registry
(define-read-only (get-network (leader principal))
    (map-get? cybervault-networks leader)
)

;; Get analyst details from CyberVault system
(define-read-only (get-analyst (network-leader principal) (analyst principal))
    (map-get? cybervault-analysts { network-leader: network-leader, analyst: analyst })
)

;; Check if network is scanning in CyberVault system
(define-read-only (is-network-scanning (leader principal))
    (match (map-get? cybervault-networks leader)
        network-data (and (get scanning network-data) (not (get lockdown-initiated network-data)))
        false
    )
)

;; Get leader metrics from CyberVault monitoring
(define-read-only (get-leader-metrics (leader principal))
    (map-get? cybervault-leader-metrics leader)
)

;; Get valid tool types supported by CyberVault
(define-read-only (get-valid-tool-types)
    VALID-TOOL-TYPES
)

;; Calculate time since last server contact
(define-private (time-since-last-server-contact (leader principal))
    (match (map-get? cybervault-leader-metrics leader)
        metrics-data (- block-height  (get last-server-contact metrics-data))
        u0
    )
)