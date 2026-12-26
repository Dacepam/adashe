# Phase 5A–5C: Member Group Discovery and Join Requests

## Included
- 5A: Private `Group_Join_Request__c` data model, member/group lookups, status, optional member message, submission timestamp and unique pending-request key.
- 5B: Active-group catalog with search and pagination. Groups where the member already has an Active membership or Pending request are excluded.
- 5C: Authenticated member request submission and personal request-history tracking.
- Dedicated `Adashe_Member_Group_Discovery` permission set and deployment manifest.

## Security boundaries
- The controller resolves the member only from `Member__c.User__c = UserInfo.getUserId()`; the browser cannot submit a member ID.
- Queries and inserts use explicit system access only after deriving the current member identity and validating that the target group is Active.
- The UI/API exposes no member wallets, ledger entries, contributions, or other members' join requests.
- The permission set grants Apex access and read-only object permissions; it does not grant direct join-request CRUD or View All/Modify All.
- Approval/rejection, chairman review, membership creation, invitation and activation integration are deliberately excluded. They belong to Phase 5D–5F.
- `Request_Key__c` is unique but intentionally optional. Phase 5D/5E must clear it when a request leaves Pending, allowing a member to submit a fresh request after a prior decision while preserving request history.

## Deploy from the repository root
```bash
sf project deploy start --manifest manifest/phase-5a-5c-member-discovery.xml --target-org adashe-dev --dry-run --test-level RunSpecifiedTests --tests MemberGroupDiscoveryControllerTest
```

If validation succeeds:
```bash
sf project deploy quick --job-id <VALIDATION_JOB_ID> --target-org adashe-dev
```

Assign `Adashe Member Group Discovery` to the member portal permission set group or the appropriate member users after deployment. Do not assign it to chairmen as a substitute for the separate Phase 5D review permission.

## Portal assembly deferred
The LWC is exposed to Experience Cloud but is not inserted into `adasheHome`, navigation or a published route in this batch. Assemble/publish only after Phase 5D–5F are complete.

## Test scope
The Apex test covers active-only discovery, filtering, pagination, submission, member request tracking, duplicate prevention, inactive-group rejection and unlinked-login rejection. Execute the specified test in the target org before quick deploy.
