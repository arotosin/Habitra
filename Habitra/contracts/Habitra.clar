;; Habitra Smart Contract
;; A decentralized habit tracking and incentive system

;; Contract constants
(define-constant CHAIN_FOUNDER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_HABIT_NOT_FOUND (err u101))
(define-constant ERR_HABIT_ALREADY_TRACKED (err u102))
(define-constant ERR_INVALID_STREAK (err u103))
(define-constant ERR_INSUFFICIENT_DEPOSIT (err u104))
(define-constant ERR_REWARD_ALREADY_WITHDRAWN (err u105))
(define-constant ERR_STREAK_NOT_COMPLETE (err u106))
(define-constant ERR_INVALID_GOAL (err u107))

;; Data variables
(define-data-var habit-counter uint u0)
(define-data-var total-rewards-withdrawn uint u0)

;; Habit structure
(define-map habits
  { habit-id: uint }
  {
    founder: principal,
    habit-name: (string-ascii 100),
    motivation: (string-ascii 500),
    target-streak: uint,
    reward-deposit: uint,
    lifestyle-tag: (string-ascii 50),
    initiated-at: uint,
    is-active: bool
  }
)

;; Tracker progress tracking
(define-map tracker-habits
  { tracker: principal, habit-id: uint }
  {
    current-streak: uint,
    goal-reached: bool,
    reached-at: (optional uint),
    reward-withdrawn: bool
  }
)

;; Lifestyle tag categories
(define-map lifestyle-tags
  { lifestyle-tag: (string-ascii 50) }
  { habit-count: uint }
)

;; Tracker statistics
(define-map tracker-stats
  { tracker: principal }
  {
    total-habits: uint,
    completed-habits: uint,
    total-rewards: uint,
    joined-at: uint
  }
)

;; Streak leaderboard
(define-map streak-leaderboard
  { tracker: principal }
  {
    streak-points: uint,
    position: uint,
    last-update: uint
  }
)

;; Public functions

;; Create a new habit challenge
(define-public (create-habit 
  (habit-name (string-ascii 100))
  (motivation (string-ascii 500))
  (target-streak uint)
  (reward-deposit uint)
  (lifestyle-tag (string-ascii 50)))
  (let
    (
      (habit-id (+ (var-get habit-counter) u1))
      (founder tx-sender)
    )
    (asserts! (> target-streak u0) ERR_INVALID_GOAL)
    (asserts! (> reward-deposit u0) ERR_INSUFFICIENT_DEPOSIT)
    
    ;; Transfer reward deposit to contract
    (try! (stx-transfer? reward-deposit founder (as-contract tx-sender)))
    
    ;; Create habit
    (map-set habits
      { habit-id: habit-id }
      {
        founder: founder,
        habit-name: habit-name,
        motivation: motivation,
        target-streak: target-streak,
        reward-deposit: reward-deposit,
        lifestyle-tag: lifestyle-tag,
        initiated-at: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Update habit counter
    (var-set habit-counter habit-id)
    
    ;; Update lifestyle tag count
    (update-lifestyle-tag-count lifestyle-tag)
    
    ;; Initialize founder stats if needed
    (initialize-tracker-stats founder)
    
    (ok habit-id)
  )
)

;; Start tracking a habit
(define-public (start-tracking (habit-id uint))
  (let
    (
      (habit (unwrap! (map-get? habits { habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
      (tracker tx-sender)
    )
    (asserts! (get is-active habit) ERR_HABIT_NOT_FOUND)
    
    ;; Check if tracker already tracking
    (match (map-get? tracker-habits { tracker: tracker, habit-id: habit-id })
      existing-habit ERR_HABIT_ALREADY_TRACKED
      (begin
        ;; Create initial tracking entry
        (map-set tracker-habits
          { tracker: tracker, habit-id: habit-id }
          {
            current-streak: u0,
            goal-reached: false,
            reached-at: none,
            reward-withdrawn: false
          }
        )
        
        ;; Initialize tracker stats if needed
        (initialize-tracker-stats tracker)
        
        ;; Update tracker total habits
        (increment-total-habits tracker)
        
        (ok true)
      )
    )
  )
)

;; Log progress and build streak
(define-public (log-progress (habit-id uint) (days-logged uint))
  (let
    (
      (habit (unwrap! (map-get? habits { habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
      (tracker tx-sender)
      (tracking-data (unwrap! (map-get? tracker-habits { tracker: tracker, habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
    )
    (asserts! (get is-active habit) ERR_HABIT_NOT_FOUND)
    (asserts! (not (get goal-reached tracking-data)) ERR_HABIT_ALREADY_TRACKED)
    (asserts! (> days-logged u0) ERR_INVALID_STREAK)
    
    (let
      (
        (new-streak (+ (get current-streak tracking-data) days-logged))
        (target (get target-streak habit))
        (is-goal-reached (>= new-streak target))
      )
      ;; Update streak
      (map-set tracker-habits
        { tracker: tracker, habit-id: habit-id }
        {
          current-streak: new-streak,
          goal-reached: is-goal-reached,
          reached-at: (if is-goal-reached (some stacks-block-height) none),
          reward-withdrawn: false
        }
      )
      
      ;; If goal reached, update tracker stats
      (if is-goal-reached
        (begin
          (increment-completed-habits tracker)
          (update-streak-leaderboard tracker)
        )
        true
      )
      
      (ok new-streak)
    )
  )
)

;; Withdraw reward for completed habit
(define-public (withdraw-reward (habit-id uint))
  (let
    (
      (habit (unwrap! (map-get? habits { habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
      (tracker tx-sender)
      (tracking-data (unwrap! (map-get? tracker-habits { tracker: tracker, habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
    )
    (asserts! (get goal-reached tracking-data) ERR_STREAK_NOT_COMPLETE)
    (asserts! (not (get reward-withdrawn tracking-data)) ERR_REWARD_ALREADY_WITHDRAWN)
    
    (let
      (
        (reward-deposit (get reward-deposit habit))
      )
      ;; Transfer reward to tracker
      (try! (as-contract (stx-transfer? reward-deposit tx-sender tracker)))
      
      ;; Mark reward as withdrawn
      (map-set tracker-habits
        { tracker: tracker, habit-id: habit-id }
        (merge tracking-data { reward-withdrawn: true })
      )
      
      ;; Update tracker rewards earned
      (add-rewards-earned tracker reward-deposit)
      
      ;; Update total rewards withdrawn
      (var-set total-rewards-withdrawn (+ (var-get total-rewards-withdrawn) reward-deposit))
      
      (ok reward-deposit)
    )
  )
)

;; Deactivate habit (only founder can do this)
(define-public (deactivate-habit (habit-id uint))
  (let
    (
      (habit (unwrap! (map-get? habits { habit-id: habit-id }) ERR_HABIT_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get founder habit)) ERR_NOT_AUTHORIZED)
    
    (map-set habits
      { habit-id: habit-id }
      (merge habit { is-active: false })
    )
    
    (ok true)
  )
)

;; Private functions

;; Initialize tracker stats
(define-private (initialize-tracker-stats (tracker principal))
  (match (map-get? tracker-stats { tracker: tracker })
    existing-stats true
    (map-set tracker-stats
      { tracker: tracker }
      {
        total-habits: u0,
        completed-habits: u0,
        total-rewards: u0,
        joined-at: stacks-block-height
      }
    )
  )
)

;; Update lifestyle tag count
(define-private (update-lifestyle-tag-count (lifestyle-tag (string-ascii 50)))
  (let
    (
      (current-count (default-to u0 (get habit-count (map-get? lifestyle-tags { lifestyle-tag: lifestyle-tag }))))
    )
    (map-set lifestyle-tags
      { lifestyle-tag: lifestyle-tag }
      { habit-count: (+ current-count u1) }
    )
  )
)

;; Increment total habits
(define-private (increment-total-habits (tracker principal))
  (let
    (
      (current-stats (unwrap-panic (map-get? tracker-stats { tracker: tracker })))
    )
    (map-set tracker-stats
      { tracker: tracker }
      (merge current-stats { total-habits: (+ (get total-habits current-stats) u1) })
    )
  )
)

;; Increment completed habits
(define-private (increment-completed-habits (tracker principal))
  (let
    (
      (current-stats (unwrap-panic (map-get? tracker-stats { tracker: tracker })))
    )
    (map-set tracker-stats
      { tracker: tracker }
      (merge current-stats { completed-habits: (+ (get completed-habits current-stats) u1) })
    )
  )
)

;; Add rewards earned
(define-private (add-rewards-earned (tracker principal) (reward-deposit uint))
  (let
    (
      (current-stats (unwrap-panic (map-get? tracker-stats { tracker: tracker })))
    )
    (map-set tracker-stats
      { tracker: tracker }
      (merge current-stats { total-rewards: (+ (get total-rewards current-stats) reward-deposit) })
    )
  )
)

;; Update streak leaderboard
(define-private (update-streak-leaderboard (tracker principal))
  (let
    (
      (tracker-data (unwrap-panic (map-get? tracker-stats { tracker: tracker })))
      (streak-points (get completed-habits tracker-data))
    )
    (map-set streak-leaderboard
      { tracker: tracker }
      {
        streak-points: streak-points,
        position: u0,
        last-update: stacks-block-height
      }
    )
  )
)

;; Read-only functions

;; Get habit details
(define-read-only (get-habit (habit-id uint))
  (map-get? habits { habit-id: habit-id })
)

;; Get tracker progress
(define-read-only (get-tracker-progress (tracker principal) (habit-id uint))
  (map-get? tracker-habits { tracker: tracker, habit-id: habit-id })
)

;; Get tracker stats
(define-read-only (get-tracker-stats (tracker principal))
  (map-get? tracker-stats { tracker: tracker })
)

;; Get leaderboard entry
(define-read-only (get-leaderboard-entry (tracker principal))
  (map-get? streak-leaderboard { tracker: tracker })
)

;; Get habit counter
(define-read-only (get-habit-counter)
  (var-get habit-counter)
)

;; Get total rewards withdrawn
(define-read-only (get-total-rewards-withdrawn)
  (var-get total-rewards-withdrawn)
)

;; Get lifestyle tag info
(define-read-only (get-lifestyle-tag-info (lifestyle-tag (string-ascii 50)))
  (map-get? lifestyle-tags { lifestyle-tag: lifestyle-tag })
)

;; Check if habit goal is reached
(define-read-only (is-habit-completed (tracker principal) (habit-id uint))
  (match (map-get? tracker-habits { tracker: tracker, habit-id: habit-id })
    tracking-data (get goal-reached tracking-data)
    false
  )
)

;; Get streak percentage
(define-read-only (get-streak-percentage (tracker principal) (habit-id uint))
  (let
    (
      (habit (unwrap! (map-get? habits { habit-id: habit-id }) (err u0)))
      (tracking-data (unwrap! (map-get? tracker-habits { tracker: tracker, habit-id: habit-id }) (err u0)))
    )
    (ok (/ (* (get current-streak tracking-data) u100) (get target-streak habit)))
  )
)