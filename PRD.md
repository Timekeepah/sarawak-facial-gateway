# Sarawak Facial Gateway (SFG) — Product Requirements Document

**Product authority:** Accepted final SFG proposal, interpreted under current organizer requirements and the locked team integration contract v1.2.
**Role:** This is the single product-truth document for the build, landing page, and pitch. Do not create a parallel `requirements.md`.

## Overview

Sarawak Facial Gateway (SFG) is a standalone, optional AI computer-vision identity and access layer for accessible public-service kiosks in Sarawak. It offers an additional channel for people who can use an accessible kiosk but struggle with multi-step smartphone authentication. It complements rather than replaces SarawakPass, assisted counters, cards, or other approved access methods.

The 24-hour prototype is limited to one end-to-end public-service access flow: assisted enrolment at an authorised counter, kiosk face and liveness verification, mandatory PIN confirmation, one simulated service-access decision, and an auditable event.

The official build window is active. The hard submission deadline is **10:00 AM MYT on 24 August 2026** and final pitching begins at **11:00 AM MYT on 24 August 2026**. The judging weights—working build 25%, Sarawak problem fit 20%, AI utilisation 20%, Pitch & Q&A 20%, and Innovation 15%—are execution context, not product requirements. SFG scope must not expand merely to chase rubric points.

## Problem Statement

Sarawak's growing digital public-service delivery can create an accessibility gap for citizens who have difficulty with smartphone workflows, passwords, two-factor authentication, small interfaces, or unfamiliar applications. Elderly Sarawakians and persons with disabilities or special needs may still depend on a family member or counter officer to pass the digital identity layer even when the service itself is online. SFG addresses the narrow bottleneck of independent identity verification at a public-service point through an accessible, optional kiosk channel.

## Target Users

- Elderly Sarawakians, particularly people aged 65 and above, who have difficulty independently completing smartphone-based authentication.
- Persons with disabilities or special needs who can use an accessible kiosk but face barriers with multi-step mobile interfaces, credential handling, or small-screen interaction.
- Institutional beneficiaries: Sarawak public-service agencies and counter staff needing an additional auditable access channel for citizens requiring simpler assisted authentication.

## User Stories

- As an eligible citizen, I want to enrol once with consent and authorised-counter assistance so that I can later use an SFG-enabled kiosk without a smartphone at the point of service.
- As an eligible citizen, I want large touch targets, high contrast, and clear prompts so that I can complete the kiosk flow more independently.
- As an enrolled citizen, I want a live facial match followed by my personal PIN so that my face alone cannot authorize access.
- As a citizen who cannot or does not wish to use SFG, I want existing assisted and approved access channels to remain available.
- As an authorised counter officer, I want to assist identity checking, PaddleOCR-assisted document capture, consent, face capture, template enrolment, and PIN setup without treating OCR as citizen authentication or proof of document authenticity.
- As a public-service operator, I want one safe, auditable verification/access event after the final decision so that the simulated access outcome is accountable without enabling tracking or surveillance.

## Feature Requirements

### MUST-HAVE

- Prove one version-compatible **SFG Shared Biometric Core** using the proposal-named YuNet, Silent Face Anti-Spoofing, and SFace components. Enrolment and kiosk must share a compatible SFace model/version, preprocessing method, template format, and comparison policy.
- Provide assisted registration only at an authorised counter: consent, authorised identity checking, PaddleOCR-assisted document capture, face capture, YuNet detection/alignment, passive PAD/liveness, compatible SFace template generation, protected linkage to the citizen identity, PIN setup, and raw captured-image discard after template generation.
- PaddleOCR-assisted document capture is part of authorised enrolment. Its exact depth is decided during the build. PaddleOCR does not authenticate citizens, prove document authenticity, or participate in kiosk facial matching.
- At the kiosk, capture a fresh face, detect/align it with YuNet, perform passive PAD/liveness, generate a fresh compatible SFace template, transmit it only across the approved protected boundary, and compare it server-side against enrolled template data according to the final matching architecture.
- Preserve the authorization invariant: `MATCH_CONFIRMED` identifies an eligible enrolled account but never authorizes access. The mandatory correct PIN is a separate factor; face match plus mandatory PIN is required before `AUTHORIZATION_GRANTED` and simulated access can be granted.
- Fail closed on missing, uncertain, rejected, ambiguous, or error states in capture, PAD, matching, PIN, backend, database, model, camera, or session processing.
- Record one safe auditable verification/access event after the final decision using trusted backend/server time.
- Protect privacy and biometric data: SFG is opt-in, stores encrypted enrolled facial templates rather than raw facial photographs, keeps raw captures/fresh probes/transient PIN input only for approved processing, never stores plaintext PIN, and performs no continuous identification, tracking, or surveillance.
- Keep existing assisted service channels available.

### SHOULD-HAVE

- Accessible kiosk interaction with large text and touch targets, high contrast, plain-language prompts, text plus icons, one primary action per state, visible focus/keyboard support where applicable, retry/cancel/help routes, timeout warning, and an assisted-service fallback.
- Safe user-facing responses that never reveal internal IDs, candidate identities, similarity/PAD scores, templates, secrets, or technical stack traces.
- A clear reset path that clears raw capture, fresh template, displayed identity information, and plaintext PIN from transient state after completion, rejection, cancellation, timeout, or error.
- Honest demo evidence for completion time, independent completion rate, genuine and impostor matching outcomes, and rejection of simple presentation attacks such as printed photographs. No result is claimed until measured.

### NICE-TO-HAVE

These are secondary/post-core kiosk refinements and must not delay the working proposal skeleton:

- Poster-inspired split layout with camera guidance on the left and the current contextual action on the right.
- Optional front/left/right capture guidance only if target-device evidence shows it helps or does not harm reliability, speed, PAD, or accessibility.
- Temporarily freeze the accepted capture and show the minimum approved citizen display name for an optional post-match “Is this you?” confirmation.
- Display-only local kiosk clock/date; it must never set audit truth.
- Polished PIN and success states showing the approved display name, human-readable kiosk name, and trusted backend completion time.

## Simple User Flow

1. At an authorised counter, the citizen consents and authorised staff perform identity checking.
2. PaddleOCR assists document capture; authorised staff retain identity-checking responsibility.
3. The system captures a face, uses YuNet for detection/alignment, performs passive PAD/liveness, creates a compatible SFace facial template, encrypts and links the enrolled template to the citizen identity, creates a protected PIN verifier, and discards the captured facial image.
4. At the kiosk, the citizen starts a session and supplies a fresh face capture.
5. The shared core performs YuNet detection/alignment, passive PAD/liveness, and compatible fresh SFace template generation.
6. The fresh template crosses only the approved protected backend boundary; FastAPI orchestrates server-side comparison against enrolled template data according to the final matching architecture.
7. If no valid match exists, the flow denies or retries safely without exposing candidates or scores. If a valid match exists, the optional identity-confirmation refinement may run.
8. The citizen enters the mandatory PIN. The trusted backend verifies it for the same valid session.
9. Only after every active gate passes does the backend grant authorization, record one simulated service-access outcome, create the auditable event using trusted server time, return minimum safe UI fields, and clear sensitive transient state.

## Approved / Intended Technology Stack

- **OpenCV YuNet:** face detection and landmark information for alignment; not identity, liveness, or authorization.
- **Silent Face Anti-Spoofing:** passive PAD/liveness intended to help reject simple presentation attacks; no universal spoof-resistance claim.
- **OpenCV SFace:** compatible facial template generation and similarity comparison; not liveness or authorization by itself.
- **PaddleOCR:** assisted document capture during authorised enrolment, with exact implementation depth decided during build; not citizen authentication or document-authenticity proof.
- **FastAPI:** proposal-named trusted backend framework for request/session validation, biometric-match orchestration, PIN verification, authorization, safe responses, and audit-event creation.
- **Supabase/PostgreSQL:** selected supporting persistence behind the trusted backend boundary; not a product feature. The schema and exact backend connection method remain unresolved.
- **Vercel:** team-approved deployment/hosting infrastructure for the public/demo workflow, not a product feature or AI tool. The final topology, including whether FastAPI is hosted there, remains unresolved pending proof.
- **AI-assisted workstream tooling:** OpenClaw, Sol, Luna, and optional Ox Alpha support the kiosk workstream; they are not SFG runtime features and are not a mandatory team-wide toolchain.

## Demo Success Metrics

- The smallest complete proposal flow runs end to end rather than existing only as presentation material.
- A known enrolled user with a live accepted face and correct PIN receives one simulated access grant and an auditable event.
- Correct face with incorrect PIN never grants access.
- Unknown or ambiguous face never grants access.
- Capture, PAD, model, camera, backend, database, network, and session errors fail closed.
- Raw face captures, fresh templates, plaintext PINs, candidates, scores, and secrets are absent from unsafe persistence, frontend output, normal logs, Git, documentation, and prompts.
- Completion time, independent completion rate, genuine/impostor outcomes, and simple presentation-attack outcomes are measured and reported truthfully with environment and limitations; no numeric target or achieved result is invented here.

## Out of Scope

- Real government-system integration or replacement of SarawakPass, counters, cards, or other approved access methods.
- Citizen self-service smartphone/mobile registration or authentication.
- Continuous identification, background recognition, surveillance, or user tracking.
- Production-readiness, security-certification, universal PAD, or accuracy claims without evidence.
- Payment, wallet, merchant/POS, transport, or multi-service functionality.
- Broad administrative or management dashboards. A teammate-owned demo interface is only an approved presentation surface and must not add management scope; the assisted-registration interface remains distinct.
- Training or independently fine-tuning incompatible SFace models; actual weight training requires explicit approval and proven compatibility.
- Product scope added solely for competition rubric points.
- Deployment infrastructure presented as product functionality.

## High-Level Build Milestones

1. **SFG Shared Biometric Core proof:** load and exercise compatible YuNet, Silent Face PAD, and SFace components; prove reproducible compatible template generation/comparison and fail-closed smoke behaviour on the target environment.
2. **Proposal skeleton:** build compatible assisted-enrolment template creation/storage and kiosk fresh-template server-side comparison against enrolled template data according to the final matching architecture.
3. **Authentication and audit:** add mandatory PIN verification, trusted authorization, one simulated access outcome, and an auditable event.
4. **Secondary kiosk refinements:** add only evidence-supported accessibility and UI refinements after the skeleton works and remains stable.

## Genuine Unresolved Inputs

- Confirmed human owners and backups for overall scope, registration, kiosk, shared core, FastAPI/contract, Supabase/secrets, and final integration/demo.
- Target laptop, camera, runtime, and available hardware.
- Exact model assets, versions, checksums, template serialization, and compatibility metadata.
- Final matching architecture; whether it uses 1:N ambiguity handling; calibrated `SFACE_MATCH_THRESHOLD`; and, only if 1:N is selected, `SFACE_AMBIGUITY_MARGIN`.
- Whether the selected PAD implementation exposes compatible scalar-threshold semantics and, only if so, calibrated PAD accept/reject thresholds.
- Supabase backend connection method, physical schema, access controls, and any genuinely required additional secret/configuration names under change control.
- API endpoints and request/response shapes.
- Exact controlled values for `audit_event_type`.
- PIN attempt policy and session timeout.
- Real URLs, CORS origins, and final deployment topology, including whether FastAPI is proven suitable for Vercel hosting.
- PaddleOCR language/model choice and exact document-capture depth for the demo document.
- Whether guided pose capture survives reliability/accessibility testing; final citizen-facing facility/access wording; consenting validation participants; and any newer organizer instruction.
