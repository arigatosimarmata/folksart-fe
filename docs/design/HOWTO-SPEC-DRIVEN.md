# HOWTO: Spec-Driven Development (Folksart)

This document outlines the workflow for implementing UI/UX components from Design System Notes (DSN) while adhering to the **Humane Governance Architecture**.

## 1. DSN Implementation Workflow

DSN files are located in `project/dsn/folksart-web-dsn/`. Each feature folder contains:
- `code.html`: The HTML structure and Tailwind/CSS classes representing the design spec.
- `screen.png`: A visual reference of the expected output.

**Steps:**
1. **Analyze:** Open the `code.html` to identify layout patterns (Fluid Grid, spacing, typography).
2. **Map:** Match HTML elements to Flutter widgets using the **Component Mapping** table below.
3. **Refine:** Apply Design Tokens to ensure consistency with the Humane Governance system.
4. **Test:** Validate against the `screen.png` reference.

## 2. Design System Tokens (Humane Governance)

Strict adherence to these tokens is mandatory:

### Typography
- **Primary Font:** `Inter`
- **Body Line-height:** 1.5 - 1.6
- **Accessibility:** Ensure high contrast between text and background.

### Colors
- **Background:** `#F9FAFB` (Off-white)
- **Text:** `#111827` (Charcoal)
- **Primary Action:** `#2563EB` (Accessible Blue)
- **Semantic Colors:** Use established tokens for Error, Warning, and Success states.

### Layout & Spacing
- **Base Unit:** 8px
- **Standard Spacing:**
  - `sm`: 8px
  - `md`: 16px
  - `lg`: 24px
  - `xl`: 32px
- **Grid:**
  - **Desktop:** 12-column Fluid Grid.
  - **Mobile:** 4-column Fluid Grid.
- **Rules:** Always wrap mobile layouts in `SafeArea`.

### Shapes & Shadows
- **Border Radius:**
  - `8px` for inputs and buttons.
  - `16px` for cards and bottom sheets.
- **Shadows:** Use ambient shadows or tonal layers instead of heavy borders.
- **Interactions:** Prefer **Bottom Sheets** over Modals on mobile devices.
- **Touch Target:** Minimum 44x44dp for all interactive elements.

## 3. Technical Requirements

### State Management
- **Pattern:** BLoC or Riverpod.
- **Models:** Use `freezed` for immutable models (e.g., `AuthState`).
- **Routing:** State-driven routing:
  - `INTERNAL` role -> Backoffice.
  - `EXTERNAL` + `organizationId` -> B2B Merchant Portal.
  - `EXTERNAL` (no org) -> B2C Consumer App.

### Networking (Dio)
- **Interceptor:** A single interceptor MUST inject:
  - `Authorization: Bearer <token>`
  - `X-Device-Id`
- **Financial Transactions:** MUST include `X-Idempotency-Key` (UUID).
- **Global Error Handling:**
  - `401 Unauthorized`: Trigger forced logout and redirect to `/login`.
  - `403 Forbidden`: Trigger Max Device Limit (5) modal if applicable.

### Security
- **Sensitive Data:** Use `flutter_secure_storage` for Opaque Tokens.
- **Biometrics:** Use `local_auth` for login authentication.

### File Storage (KYC/Uploads)
- **Strategy:** NEVER proxy images through the backend.
  1. Request Presigned URL from API Gateway.
  2. Upload directly to S3/MinIO from Flutter.
  3. Send the resulting URI to the Backend.

## 4. Component Mapping (HTML -> Flutter)

| HTML Element/Pattern | Flutter Widget | Notes |
| :--- | :--- | :--- |
| `flex flex-col` | `Column` | Use `MainAxisAlignment` and `CrossAxisAlignment`. |
| `flex flex-row` | `Row` | |
| `grid-cols-12` | `GridView` or `CustomLayout` | Implement fluid 12-col grid. |
| `rounded-lg` (8px) | `RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))` | |
| `rounded-2xl` (16px)| `RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))`| |
| `bg-[#2563EB]` | `ElevatedButton.styleFrom(backgroundColor: Color(0xFF2563EB))` | |
| `shadow-sm/md` | `BoxShadow` | Use ambient/tonal shadows. |
