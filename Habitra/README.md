# Habitra Smart Contract

A decentralized habit tracking and incentive system built on the Stacks blockchain. HabitChain enables users to create habit challenges with monetary rewards, track their progress, and earn cryptocurrency for achieving their goals.

## Overview

Habitra transforms personal habit building into a rewarding blockchain experience. Users can create habits, deposit rewards, track progress, and withdraw earnings upon completing their goals. The system features streak tracking, leaderboards, and lifestyle categorization.

## Features

### Core Functionality
- **Habit Creation**: Create custom habit challenges with reward deposits
- **Progress Tracking**: Log daily progress and build streaks
- **Reward System**: Earn cryptocurrency for completing habit goals
- **Lifestyle Tags**: Categorize habits for better organization
- **Leaderboard**: Compete with others based on completed habits
- **Statistics**: Track personal performance and achievements

### Key Components
- Decentralized storage using Clarity maps
- Automatic reward distribution
- Streak calculation and goal validation
- Founder controls for habit management
- Comprehensive user statistics

## Smart Contract Architecture

### Data Structures

#### Habits Map
Stores habit challenge details including:
- Founder (creator) address
- Habit name and motivation
- Target streak duration
- Reward deposit amount
- Lifestyle category tag
- Creation timestamp and active status

#### Tracker-Habits Map
Tracks individual user progress for each habit:
- Current streak count
- Goal completion status
- Completion timestamp
- Reward withdrawal status

#### Tracker Stats Map
Maintains user statistics:
- Total habits tracked
- Completed habits count
- Total rewards earned
- Join date

#### Leaderboard Map
Ranks users based on:
- Streak points (completed habits)
- Position ranking
- Last update timestamp

#### Lifestyle Tags Map
Aggregates habit categories with total count per tag

## Public Functions

### `create-habit`
Creates a new habit challenge with reward deposit.

**Parameters:**
- `habit-name` (string-ascii 100): Name of the habit
- `motivation` (string-ascii 500): Description or motivation
- `target-streak` (uint): Number of days to complete the habit
- `reward-deposit` (uint): STX amount deposited as reward
- `lifestyle-tag` (string-ascii 50): Category tag (e.g., "fitness", "productivity")

**Returns:** `(ok habit-id)` or error

**Example Usage:**
```clarity
(contract-call? .habitchain create-habit 
  "Daily Exercise" 
  "Get fit and healthy this year" 
  u30 
  u1000000 
  "fitness")
```

### `start-tracking`
Begin tracking an existing habit challenge.

**Parameters:**
- `habit-id` (uint): ID of the habit to track

**Returns:** `(ok true)` or error

**Example Usage:**
```clarity
(contract-call? .habitchain start-tracking u1)
```

### `log-progress`
Record progress and update streak count.

**Parameters:**
- `habit-id` (uint): ID of the habit being tracked
- `days-logged` (uint): Number of days to add to current streak

**Returns:** `(ok new-streak)` with updated streak count

**Example Usage:**
```clarity
(contract-call? .habitchain log-progress u1 u1)
```

### `withdraw-reward`
Claim reward after completing a habit goal.

**Parameters:**
- `habit-id` (uint): ID of the completed habit

**Returns:** `(ok reward-amount)` or error

**Requirements:**
- Goal must be reached
- Reward not previously withdrawn

**Example Usage:**
```clarity
(contract-call? .habitchain withdraw-reward u1)
```

### `deactivate-habit`
Deactivate a habit (founder only).

**Parameters:**
- `habit-id` (uint): ID of the habit to deactivate

**Returns:** `(ok true)` or error

**Authorization:** Only the habit founder can deactivate

## Read-Only Functions

### `get-habit`
Retrieve complete habit details.

**Parameters:** `habit-id` (uint)

**Returns:** Habit details or none

### `get-tracker-progress`
Get user's progress on a specific habit.

**Parameters:** 
- `tracker` (principal): User address
- `habit-id` (uint): Habit ID

**Returns:** Progress details or none

### `get-tracker-stats`
Retrieve user's overall statistics.

**Parameters:** `tracker` (principal)

**Returns:** Statistics object or none

### `get-leaderboard-entry`
Get user's leaderboard position.

**Parameters:** `tracker` (principal)

**Returns:** Leaderboard data or none

### `get-habit-counter`
Get total number of habits created.

**Returns:** Total habit count (uint)

### `get-total-rewards-withdrawn`
Get cumulative rewards distributed.

**Returns:** Total STX withdrawn (uint)

### `get-lifestyle-tag-info`
Get information about a lifestyle category.

**Parameters:** `lifestyle-tag` (string-ascii 50)

**Returns:** Tag information or none

### `is-habit-completed`
Check if user completed a habit.

**Parameters:**
- `tracker` (principal): User address
- `habit-id` (uint): Habit ID

**Returns:** Boolean completion status

### `get-streak-percentage`
Calculate progress percentage toward goal.

**Parameters:**
- `tracker` (principal): User address
- `habit-id` (uint): Habit ID

**Returns:** `(ok percentage)` as uint (0-100+)

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | User lacks permission |
| u101 | ERR_HABIT_NOT_FOUND | Habit does not exist |
| u102 | ERR_HABIT_ALREADY_TRACKED | User already tracking this habit |
| u103 | ERR_INVALID_STREAK | Invalid streak value provided |
| u104 | ERR_INSUFFICIENT_DEPOSIT | Reward deposit too low |
| u105 | ERR_REWARD_ALREADY_WITHDRAWN | Reward claimed already |
| u106 | ERR_STREAK_NOT_COMPLETE | Goal not yet reached |
| u107 | ERR_INVALID_GOAL | Invalid target streak |

## Usage Flow

### Creating and Completing a Habit

1. **Create Habit** → Founder deposits STX and sets parameters
2. **Start Tracking** → Users begin tracking the habit
3. **Log Progress** → Users log daily/weekly progress
4. **Reach Goal** → Streak meets or exceeds target
5. **Withdraw Reward** → User claims deposited STX

### Example Workflow

```clarity
;; 1. Alice creates a 30-day meditation habit with 10 STX reward
(contract-call? .habitchain create-habit 
  "Daily Meditation" 
  "Improve mental clarity" 
  u30 
  u10000000 
  "mindfulness")
;; Returns: (ok u1)

;; 2. Bob starts tracking habit #1
(contract-call? .habitchain start-tracking u1)
;; Returns: (ok true)

;; 3. Bob logs progress daily
(contract-call? .habitchain log-progress u1 u1)  ;; Day 1
(contract-call? .habitchain log-progress u1 u1)  ;; Day 2
;; ... continues for 30 days

;; 4. After reaching 30 days, Bob withdraws reward
(contract-call? .habitchain withdraw-reward u1)
;; Returns: (ok u10000000) - Bob receives 10 STX
```

## Security Considerations

- **Authorization**: Only habit founders can deactivate their habits
- **Reward Protection**: Rewards cannot be withdrawn twice
- **Validation**: All inputs are validated before state changes
- **Immutability**: Completed streaks and rewards are permanently recorded
- **STX Transfer**: Uses built-in Stacks token transfer mechanisms

## Development & Testing

### Prerequisites
- Clarity CLI or Clarinet
- Stacks blockchain testnet access
- STX tokens for testing

### Deployment
1. Deploy contract to Stacks blockchain
2. Note contract address for interactions
3. Fund contract creator with STX for testing

### Testing Scenarios
- Create habits with various parameters
- Test multiple users tracking same habit
- Verify reward calculations
- Test error conditions
- Validate leaderboard updates

## Potential Enhancements

- **NFT Badges**: Award unique NFTs for milestone achievements
- **Social Features**: Add friend challenges and group habits
- **Dynamic Rewards**: Scale rewards based on difficulty or duration
- **Penalty System**: Add accountability through deposits that can be lost
- **Multi-token Support**: Accept different token types as rewards
- **Habit Templates**: Pre-defined popular habit challenges
- **Analytics Dashboard**: Visualize trends and insights