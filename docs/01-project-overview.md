# CampusCare_mobile_App: Project overview and architecture

CampusCare is a TAR UMT facility issue reporting and maintenance app. Students/staff report issues; admins review and assign; maintenance users complete tasks. A shared sign-in routes each user to their workspace.

Flutter UI → view models/repositories → encrypted SQLite and queued local writes → Supabase Auth/PostgreSQL/RPC/Storage. Firebase Cloud Messaging handles push. The reporter supports direct-table, shared RPC and legacy integration modes; they are not interchangeable schema setup recipes.

| Path | Responsibility |
|---|---|
| lib/main.dart | Shared app startup |
| lib/reporter/ | Reports, map, drafts and history |
| lib/admin/ | Dashboard, account and venue management, review |
| lib/maintenance/ | Task workflow and evidence |
| lib/shared/ | Auth, local database, sync, notifications |
| backend/schema.sql | Reporter profiles, campus_reports, report_updates, report_feedback |
| backend/integration/ | Shared reporter schema contract |
| backend/migrations/ | Reporter photos, locations and map |
| assets/tarumt/campus.geojson | Campus geography |
| test/ and backend/tests/ | App and database tests |

Read [reporter integration](reporter-offline-integration.md), [offline-first support](REUSABLE_OFFLINE_FIRST_SUPPORT.md), and [TAR UMT reporter guide](tarumt-reporter.md) before changing the backend. Supabase Data API/RPC calls include cc_reporter_reports and cc_submit_report in shared RPC mode; use the SQL contracts and authenticated identity instead of inventing server routes. Firebase push requires project configuration.

---
Source reviewed: `4208ceee7224` on `main`. Instructions checked against tracked files; installations, live services and tests were not executed for this documentation change.
