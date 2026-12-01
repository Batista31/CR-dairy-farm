# CHT — Charts

### CHT-001 · Vendor: daily chart
- **Requirement:** The vendor SHALL see a bar chart of liters received per day for the selected month.
- **Acceptance criteria:**
  1. One bar per day; tapping a bar shows that day's liters.
- **Priority:** Should · **Source:** D-13

### CHT-002 · Vendor: 6-month trend
- **Requirement:** The vendor SHALL see a bar chart of monthly totals for the last 6 months.
- **Acceptance criteria:**
  1. Months before joining are omitted.
- **Priority:** Could · **Source:** D-13

### CHT-003 · Admin: daily farm total
- **Requirement:** The admin SHALL see a chart of total liters per day (all vendors) for the selected month.
- **Acceptance criteria:**
  1. Values match ADB-004 day totals.
- **Priority:** Should · **Source:** D-13

### CHT-004 · Admin: vendor comparison
- **Requirement:** The admin SHALL see a horizontal bar chart of month total liters per vendor, highest first.
- **Acceptance criteria:**
  1. Values match ADB-002.
- **Priority:** Should · **Source:** D-13

### CHT-005 · Admin: single vendor daily chart
- **Requirement:** Vendor detail (admin) SHALL show that vendor's daily liters chart for the selected month.
- **Acceptance criteria:**
  1. Same as CHT-001 for that vendor.
- **Priority:** Could · **Source:** D-13

### CHT-006 · Liters only
- **Requirement:** Charts SHALL plot liters only (never money) and exclude voided entries.
- **Acceptance criteria:**
  1. No currency axis on any chart.
- **Priority:** Must · **Source:** D-11
