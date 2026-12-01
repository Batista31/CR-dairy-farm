# I18N — Languages (English + Telugu)

### I18N-001 · Two languages
- **Requirement:** Every user-visible string SHALL be available in English and Telugu through Flutter localization files; no hard-coded UI text.
- **Acceptance criteria:**
  1. A check fails the build if any string key is missing in either language.
- **Priority:** Must · **Source:** D-12

### I18N-002 · Choosing language
- **Requirement:** The user SHALL choose a language on first launch (before login) and be able to change it in Settings; the choice SHALL be saved to their profile.
- **Acceptance criteria:**
  1. Reinstalling and logging in restores the saved language.
- **Priority:** Must · **Source:** D-12

### I18N-003 · Server messages localized
- **Requirement:** Push notifications and server-generated text SHALL be in the recipient's saved language.
- **Acceptance criteria:**
  1. See NTF-010.
- **Priority:** Must · **Source:** D-12

### I18N-004 · Numbers and dates
- **Requirement:** Numbers SHALL use Western digits (0–9); dates SHALL be shown as DD MMM YYYY with month names in the selected language.
- **Acceptance criteria:**
  1. Telugu UI shows "12.5 L" and Telugu month name.
- **Priority:** Must · **Source:** D-12

### I18N-005 · User text not translated
- **Requirement:** User-entered text (names, addresses, reasons, notes) SHALL be stored and shown exactly as entered, in any script.
- **Acceptance criteria:**
  1. A Telugu shop name displays correctly in English UI.
- **Priority:** Must · **Source:** D-12
