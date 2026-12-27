# Phase 5G — Adashe Experience Cloud design system and portal navigation

## Scope

This phase applies the Adashe forest-green, warm-ivory and champagne-gold design language to the authenticated portal and the new Phase 5 member/chairman workflows.

### Included

- Global LWR styling and branding tokens under `digitalExperiences/site/Adashe1`.
- Premium member group discovery cards, search, pagination, request tracking and request dialog.
- Premium chairman join-request review cards, group selector, applicant message, decision notes and approve/decline controls.
- Updated member dashboard presentation.
- Updated chairman/platform-administrator dashboard presentation.
- Authenticated Home navigation between Overview, Discover groups (member experience), and Join requests (chairman experience).
- Existing role switcher remains available when a user has both member and chairman/admin experiences.
- Navigation is role-aware. A dual-role user sees the section links for the currently selected role; changing role returns to Overview.

## Behaviour and security

No Apex controller, sharing rule, permission set, object, field, or Phase 1–5 business rule was changed in this design phase.

The new portal sections reuse the existing controllers:
- `MemberGroupDiscoveryController`
- `ChairmanJoinRequestController`
- `PortalDashboardController`
- Existing chairman group authorization continues to protect join-request reads and decisions.

The member discovery section is rendered only when the member dashboard endpoint confirms member access. The chairman request manager is rendered only when the chairman overview endpoint confirms chairman/admin dashboard access. Server-side authorization remains authoritative; client-side navigation is not a security boundary.

## Deployment manifest

`manifest/phase-5g-experience-design-system.xml` includes the five updated LWC bundles and the existing enhanced-LWR `DigitalExperienceBundle` workspace `site/Adashe1`.

Salesforce documents enhanced LWR site content as `DigitalExperienceBundle` metadata and recommends backing up the site's folder before editing its JSON content. The bundle includes the existing site pages, routes, theme, branding and layout—not only the changed stylesheet. Review the resulting site diff before deploying.

## Pre-deployment review

1. Confirm the local branch is `phase-5g-experience-design-system`.
2. Preserve a copy of the current site source folder before any retrieve/deploy operation:
   `cp -a force-app/main/default/digitalExperiences/site/Adashe1 /tmp/Adashe1-phase5g-source-backup`
3. Review the complete change set:
   `git diff origin/phase-5d-5f-chairman-join-requests...HEAD`
4. Validate the manifest against `adashe-dev` before deployment. Use the Salesforce CLI validation flow and the org's agreed Apex test level.
5. Do not publish the Experience Cloud site until validation/deployment succeeds and the authenticated and guest experiences have been manually reviewed in Builder/site preview.

## Post-deployment smoke checks

- Guest Home still renders the public landing page and enquiry form.
- Member-only user can open Overview and Discover groups; a join request can be submitted and appears in My join requests.
- Chairman-only user can open Overview and Join requests; only administered groups are selectable and approve/decline decisions still work.
- Dual-role user can switch between Member and Chairman experiences without losing the selected role context.
- Platform administrator dashboard remains available and the existing group drilldown still works.
- Narrow/mobile viewport has no horizontal page overflow; data tables remain horizontally scrollable within their own containers.
- No member wallet or personal ledger information is added to chairman group reporting.

## Important

This phase changes the existing site's LWR DigitalExperienceBundle. It does not create a replacement site, change the site's template, delete existing pages, or publish the site.
