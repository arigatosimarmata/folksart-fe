# Folksart IAM Design Summary & Technical Report

## 🎨 Visual Direction: "Humane Governance"
The design system for Folksart focuses on **clarity, accessibility, and trust**. 
- **Palette:** A "Comfortable Light Mode" using soft grays (#F9FAFB) and high-contrast charcoal (#111827) to minimize eye strain across all age groups.
- **Typography:** Inter (Sans-Serif) with generous spacing and clear weight hierarchies.
- **Interactions:** Subtle shadows and 8px-12px corner radiuses for a modern, approachable feel.

## 🛠️ Screen Ecosystem
1.  **Landing Page:** Educational entry point highlighting SSO, KYC, and Multi-device control.
2.  **Login Page:** Integrated multi-identifier input (Email/Phone/Username) as per backend specs, including SSO providers.
3.  **Register User:** Simplified onboarding flow to reduce cognitive load.
4.  **Forgot Password:** Secure 2-step recovery process.
5.  **Email Validation:** Clear verification state with OTP input.
6.  **User Management Dashboard:** Robust CRUD interface for admins with status badges and quick actions.
7.  **KYC Verification:** Guided document upload flow with status tracking.
8.  **User Profile:** Centralized personal data management and security context.
9.  **Role Management:** Permission matrix and role tier visualization for complex governance.
10. **Notification Center:** Centralized security and system alerts.

## 🔗 Technical Integration (FE/BE)
- **Authentication:** All screens are designed to utilize the **Opaque Token + Redis** strategy. Frontend components (like the Profile and Dashboard) are prepared to send the token in the `Authorization` header.
- **Multi-Identifier Login:** The login form is a single field that maps to the backend's `OR` query logic.
- **Device Limitation:** The UI includes hooks for the `403 Forbidden` device limit response, prompting users to manage active sessions.
- **KYC Flow:** Designed for direct-to-S3 uploads, with the final URI submitted to the User Service.

## 📦 Assets & Export
- **Design System:** All tokens are defined in the `Humane Governance` system.
- **Code:** Under each screen, the underlying HTML/Tailwind CSS is available for developer handoff.
- **Icons:** Used standard accessibility-first iconography for clear visual metaphors.