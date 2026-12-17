# Phase 2 — Staff group onboarding

## Staff workflow

Launch the **Staff Group Onboarding** Screen Flow. The screen creates an inactive group with its name, description, group type, contribution amount, frequency and assigned chairman. The flow then accepts a CSV containing `First Name`, `Last Name`, `Email`, and optional `Phone` columns. Quoted CSV values and embedded commas/newlines are supported. Imports are limited to 40 rows and 100 KB per file.

The preview reports invalid rows, duplicate emails in the file, duplicate existing Member records, members already linked to the selected group, and existing Member matches. A successful import reuses a unique existing Member record or creates one, creates an active Membership, and queues an invitation for members without a linked login. A member with a login does not receive a second invitation. The staff action does not create historical contribution obligations; cycle schedule generation remains in Phase 3.

Each committed import writes a private `Group_Onboarding_Audit__c` summary with the requesting user, group and counts. A failed import rolls back new Member, Membership, invitation and audit changes. Email delivery continues through the existing Gmail API queueable and its existing named credential; this implementation adds no external service or credentials.

## Authorization and setup

Assign **Adashe Group Onboarding** to staff who are authorized to create groups and import members. The server requires `Adashe_Member_Onboarding` or `Adashe_Platform_Admin`; Apex also checks user-mode object and field access for group, membership and member writes. Member matching uses a narrowly scoped system-mode query for the submitted exact email set because Member records have private sharing. Only IDs, email values and login-link state are loaded for matching, and that information is not returned beyond the preview outcome. The import remains limited to the specifically selected group, which the running user must be able to read.

The group starts Inactive. Staff should complete the existing cycle configuration and activation process before collecting contributions. Chairman is an active Salesforce User selected at group creation. Group access continues to be governed by the existing sharing services and record model.

## Agentforce customer service status

No Agentforce agent, topic, action, prompt, or Agentforce metadata is present in the repository. This implementation environment was explicitly restricted from connecting to or validating against the Salesforce org, so the Agentforce entitlement, org feature enablement, available metadata/API support, channel configuration, and safe deployment dependencies could not be established. No agent was fabricated and no direct data-access action was added. Before implementing the customer service agent, an org administrator must confirm Agentforce availability and licensing, then provide the supported agent metadata/API and the authorized data actions. Any member-specific actions must call existing Apex authorization paths and return only caller-scoped records.

## Local verification and acceptance

`StaffGroupOnboardingControllerTest` covers CSV quoting and malformed-file handling, the authorization boundary, invitation queueing without a live callout, existing-member reuse, multiple groups, membership creation, and audit records. Existing invitation, wallet, sharing and onboarding tests remain part of regression acceptance. Apex tests and Salesforce metadata deployment validation must run in a Salesforce org; no org test or validation command is run as part of this local implementation.
