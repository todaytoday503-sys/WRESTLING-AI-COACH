# WAC Multi-Account and Admin Architecture

Status: approved product requirements; implementation blueprint (not yet deployed).

## Approved product decisions

- A coach account becomes active automatically after successful registration and email/account verification required by the chosen identity provider.
- The administrator may assign either a free entitlement or a paid subscription to each coach, with configurable duration and feature access.
- WAC Admin is a separate, administrator-only application. Coach accounts must never gain administrative access by changing local settings or editing client data.
- Every coach's teams, athletes, assessments, training plans, sessions, monitoring records, reports, and uploaded materials must be isolated from every other coach.
- Subscription expiry or suspension must not silently delete a coach's data. Apply the configured access policy while retaining the data for recovery/reactivation, subject to a published retention policy.
- Coach approval of each training program and each training session remains mandatory and is independent of account activation.

## Target components

1. **WAC Coach (Flutter Android):** coach-facing application and local offline workspace.
2. **WAC Admin (separate Flutter application):** private administrative console for account lookup, suspension/reactivation, entitlement assignment, subscription dates, support actions, and audit review.
3. **Backend API and identity service:** authentication, authorization, tenant scoping, subscription entitlement checks, and controlled synchronization.
4. **Cloud database and object storage:** shared service infrastructure with strict per-tenant access controls and private file storage.

The existing SQLite database remains the local/offline store during migration. Do not replace or discard it as part of the first account-system change.

## Identity, account, and entitlement model

Suggested server-side entities:

- `profiles`: auth user ID, display name, coach profile fields, created timestamp.
- `coach_accounts`: owner user ID, account status, created timestamp, last activity.
- `plans`: plan code, free/paid classification, feature limits and entitlements.
- `subscriptions`: coach account ID, plan ID, start/end timestamps, status, assigned-by admin ID.
- `admin_roles`: user ID, role, granted-by, granted-at. No client-side self-assignment.
- `admin_audit_log`: actor, action, target account, timestamp, reason, and safe metadata.
- Each coach-owned business record carries a non-null `owner_user_id` or `tenant_id`, with indexed ownership keys.

Registration flow:
1. User registers through the identity provider.
2. Backend creates the coach profile/account and activates it automatically after required identity verification.
3. Account receives the configured default entitlement (initially a restricted/free tier unless the administrator later assigns another plan).
4. Coach can use permitted features immediately; no manual account-approval queue.
5. Admin can later change plan, suspend/reactivate access, or set subscription dates.

## Tenant isolation and security requirements

- Enforce tenant isolation in the database/API layer, not only by filtering UI lists.
- If PostgreSQL is selected, use row-level security (RLS) policies based on the authenticated user identity for every coach-owned table.
- Deny access by default; coach policies permit only rows owned by the authenticated coach.
- Admin access uses a server-verified privileged role and narrowly scoped administrative endpoints. Never embed service-role keys or privileged secrets in either APK.
- Private object-storage paths must be tenant-scoped and protected by authorization policies or short-lived signed URLs.
- Validate ownership on every read, write, export, restore, and file operation.
- Use secure token storage, TLS, rate limiting, input validation, and account recovery protections.
- Log privileged account changes. Avoid logging passwords, access tokens, or sensitive athlete data.
- Test cross-tenant access attempts explicitly, including guessed record IDs and manipulated API requests.

## Subscription and access behavior

- Admin can assign free or paid plans and configure start/end dates and feature entitlements.
- The backend is authoritative for entitlements; hiding a button in the app is not sufficient.
- Expired paid subscriptions do not delete data. Access can move to a defined limited/read-only state until renewal or reassignment.
- Suspension blocks sign-in or protected operations according to the account policy, but preserves records.
- Display plan status and renewal/expiry information clearly to the coach.

## Local data migration and synchronization

- Keep the current SQLite schema and local workflows working while introducing account identity.
- Add a local authenticated-owner binding only after a user signs in; never silently upload demo data or one coach's local data into another coach's tenant.
- Provide an explicit, reviewable first-sync/import flow for existing local records.
- Preserve demo seed records as clearly marked demo data; do not migrate them as real athlete records by default.
- Use stable server IDs, sync status, conflict handling, retry safety, and timestamps/version fields.
- Backups and restores must preserve ownership and must not allow importing records into a tenant without an explicit confirmation and ownership validation.

## WAC Admin minimum capabilities

- Secure administrator sign-in and optional multi-factor authentication.
- Search/list coach accounts and inspect account status.
- Assign free/paid plans, set subscription duration, and manage feature entitlements.
- Suspend/reactivate accounts without deleting data.
- View a minimal audit trail of administrative actions.
- No general access to private athlete records unless a separately authorized support workflow is designed and audited.

## Implementation gates

1. Select and configure the backend/identity provider; create development and production environments.
2. Implement authentication and server-side tenant authorization before syncing real coach data.
3. Add ownership columns/migrations and RLS/API policies for every tenant-owned table.
4. Build coach registration/login and entitlement display.
5. Build WAC Admin and privileged server endpoints.
6. Add safe local-to-cloud migration/synchronization.
7. Run automated isolation/security tests with at least two separate coach accounts and one admin account.
8. Test registration, free/paid assignment, expiry, suspension/reactivation, backup/restore, and offline sync on physical Android devices.

## Non-goals and safeguards

- This document does not claim that cloud accounts, subscriptions, or WAC Admin have already been implemented.
- Do not expose admin credentials or privileged backend keys in source control or APK assets.
- Do not enable AI-generated training loads or bypass coach approval as part of account-system work.
- The scientific reference library and knowledge base remain separately governed, reviewable, and updateable.
