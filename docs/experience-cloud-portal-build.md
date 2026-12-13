# Adashe Experience Cloud portal build

## Source branch

- Branch: `sprint/7-experience-cloud-portal`
- Base: Sprint 6 onboarding branch
- New LWCs:
  - `adasheThemeLayout`: shared LWR theme layout with brand, named navigation regions, profile/sign-out control and footer.
  - `adasheHome`: public landing page.
- Existing LWCs are reused for authenticated member and administrator pages.

## Page map

Create these pages in the existing **Adashe** LWR site. Do not create a second Experience Cloud site.

| Page label | URL slug | Component | Access |
|---|---|---|---|
| Home | default home page | `adasheHome` | Public |
| Register | `register` | `memberRegistration` | Public; invitation token required |
| My Savings | `my-savings` | `memberPortalDashboard` | Authenticated members |
| Contributions | `contributions` | `memberContributionView` | Authenticated members |
| Wallet | `wallet` | `memberWalletView` | Authenticated members |
| Administration | `administration` | `adminPortalDashboard` | Platform administrators |
| Admin Wallets | `admin-wallets` | `adminWalletView` | Platform administrators |

Salesforce-managed Login, Forgot Password, Check Password and error pages should be retained. Do not create duplicates of those system pages.

The shared theme links to the slugs above. If a page is assigned a different URL slug in Experience Builder, update the corresponding link or page navigation menu.

## Deploy the new LWCs

From the local repository:

```bash
cd ~/Documents/adashe
git fetch origin
git checkout sprint/7-experience-cloud-portal
sf project deploy start \
  --source-dir force-app/main/default/lwc/adasheThemeLayout \
  --source-dir force-app/main/default/lwc/adasheHome \
  --target-org adashe-dev \
  --test-level RunLocalTests
```

This deploys only the new portal interface components. It does not deploy or replace the existing site configuration.

## Configure the shared theme

1. Open Setup → Digital Experiences → All Sites → **Adashe** → Builder.
2. Open Settings → Theme.
3. Create a theme layout named **Adashe Portal** and select **Adashe Portal Theme** as its theme layout component.
4. Assign this theme layout to the site's standard page layout/theme configuration.
5. In the theme layout's **Member Nav** region, add the existing **Member Nav** Navigation Menu component.
6. In the **Admin Nav** region, add the existing **Admin Nav** Navigation Menu component.
7. Confirm the profile control and footer render. The profile control provides Sign out for authenticated users; guest users see Sign in and Join Adashe.

The LWC theme layout exposes named slots for the existing navigation menus. It does not replace or recreate the Navigation Menu records.

## Configure navigation menu items

Use these destinations:

**Member Nav**
- Home → Home
- My Savings → My Savings
- Contributions → Contributions
- Wallet → Wallet

**Admin Nav**
- Administration → Administration
- Wallet oversight → Admin Wallets

Set the audience/visibility of admin navigation for platform administrators. The theme also renders the Admin Nav region only when the current user has the `Adashe_Platform_Admin` custom permission.

## Create the pages

For each page in the page map:

1. In Experience Builder, open Pages and choose **New Page** → **Standard Page**.
2. Create the page with the exact label and URL slug from the table.
3. Open the page canvas and add the listed existing LWC from the Components panel.
4. Set the page to use the **Adashe Portal** theme layout.
5. Save.

For Home, use `adasheHome` as the page's primary content. For all other pages, use the single mapped component as the primary content unless the page requires additional supporting content.

## Access and security

- Home and invitation registration are public.
- My Savings, Contributions and Wallet require authentication.
- Administration and Admin Wallets are for users assigned `Adashe_Platform_Admin`.
- Do not treat navigation visibility or Experience Builder page visibility as authorization. Apex controllers and Salesforce sharing must enforce record-level and action-level access.
- Do not grant Guest User access to member, membership, contribution, wallet, ledger or payout records/controllers. The invitation registration path is the narrowly scoped guest exception.
- The member registration flow remains invitation-only; do not enable unrestricted self-registration.

## Publish and acceptance

After saving the page and theme configuration, publish the existing Adashe site. Then test:

1. Guest can open Home and the invitation registration page.
2. Guest cannot open member financial pages or administrator pages.
3. An invited external member can sign in and see only their authorized member data.
4. A second external member cannot access the first member's data by changing routes or record identifiers.
5. A non-admin member cannot access administrator data or methods.
6. A platform administrator can access the administrator pages and authorized wallet oversight.
7. Navigation, profile sign-out, responsive layout and footer work on desktop and mobile.

A successful metadata deployment alone does not complete Experience Cloud acceptance. Real external-user login and cross-member/admin isolation must pass before the portal is considered production-ready.
