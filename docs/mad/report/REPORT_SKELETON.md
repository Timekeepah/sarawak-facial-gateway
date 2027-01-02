# Technical report skeleton (MAD, Group 15)

Built from the lecturer's `MAD Report Template.docx` (Drive file `1ZoUvuTZYHO0Que4SgUVjpxO8QFLTjscJ`). Headings and verifiable facts only. Every `[MEMBER]` block is for the named person to write in their own words. Nothing here has been written as final report prose, in line with the course AI policy (AI is a supplement, every member contributes their own insights, paraphrase, cite, keep academic integrity). The brief for MAD itself has no separate AI-use rule (checked against the group's PDF and the lecturer's Drive copy, which are identical).

**Cover.** Application name: [GROUP]. Group members and IDs: [GROUP]. Submission date: due 2 Jan 2027 (the brief prints 2028, a typo to confirm with the lecturer). Lecturer: Ms. Marcella Peter.

## 1 Project Overview
### 1.1 Problem statement and motivation: [MEMBER, to be assigned]
Facts available: domain Sustainable Smart City (group topic Sarawak Facial Gateway: face plus PIN payment at a kiosk, wallet on the phone).
### 1.2 Objectives: [MEMBER]
Facts available: the six essential features and the compulsory web admin (brief section 3).
### 1.3 Project team
Roster: M1 Hazami, M2 Nik Syazwan, M3 Aleef Danial, M4 Irfan Daniel, M5 Eisya (leader). Roles and contributions: [each MEMBER, own words].

## 2 Project Planning: [MEMBER, ITPM linkage is M2's]
Facts available: branches and PR history (`mad/*` off `main_MAD`), the three check-in milestones, `TRACEABILITY.md`.

## 3 UI/UX Design: [MEMBER]
Facts available: screen flow (contract section 4), one theme file, Material 3, 360 dp and 600 dp widths. Screenshots to be taken by the member who built each screen.

## 4 Application Development
### 4.1 Technical tools and architecture
Facts available (from the contract, confirm against the final code before stating): Flutter with BLoC/Cubit, Supabase (Auth, Postgres with RLS, Storage), a Python face service (detection, liveness check, template matching), React/Vite web admin, SQLite for offline receipts, geolocator and a map package for location, local notifications.
### 4.2 State management and data workflow: [MEMBER]. Diagram to be drawn by the member.
### 4.3 Feature by feature: one sub-heading per feature F1 to F8, A1 to A6, each with: what it does, where the code is, test result. Test results only from tests that were really run. Face scan results come only from `FACE_TEST_SHEET.md` once people have filled it in.
### 4.4 Data and privacy: what is stored where (profile rows, encrypted numeric face template, no camera picture kept, avatar in a private bucket), what is masked in the admin. Facts from contract sections 5 and 6.4. Known limitation to state honestly: the server does not check head direction for the three poses, and uploads over 1 MB can touch a temporary file, so the app caps frames at 400 KB.
### 4.5 Testing and known issues: [MEMBER]
### 4.6 User manual: [MEMBER]

## 5 Conclusion and reflection: [each MEMBER, own words, left empty]

## 6 AI Usage Declaration
One entry per tool in the template's form: "We used [tool] [link] to [purpose]. The output was incorporated in [where]. I subsequently modified the output by [how]." The plain log of what each tool did is in `AI_LOG.md`. Each member completes the "modified by" part for what they used.

## Appendix A Links
User manual [link]. APK [link]. Web admin [link]. GitHub [link, see open decision on which repository]. Additional materials [link].
