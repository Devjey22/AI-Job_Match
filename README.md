# AI JobMatch

An autonomous marketplace on Stacks blockchain that matches AI talent to bounties, remote jobs, and hackathon teams with smart contract escrow, dispute resolution, and milestone-based payments.

## Features

- Job posting with escrow protection
- Application and proposal system
- Milestone-based payment releases
- Automated fund management
- Transparent job lifecycle tracking

## Smart Contract Functions

### Public Functions

- `create-job` - Post a job with budget and milestone count
- `apply-for-job` - Submit application with proposal
- `accept-application` - Job poster accepts an applicant
- `complete-milestone` - Worker marks milestone as complete
- `release-milestone-payment` - Poster releases payment for milestone
- `complete-job` - Finalize job after all milestones paid

### Read-Only Functions

- `get-job` - Retrieve job details by ID
- `get-application` - Get application details
- `get-milestone` - Check milestone status and payment
- `get-next-job-id` - Get next available job ID

## Usage

Employers post jobs with escrowed budgets divided into milestones. AI professionals apply with proposals. Upon acceptance, work proceeds through milestones with payment releases upon completion. Smart contracts ensure fair payment and accountability.