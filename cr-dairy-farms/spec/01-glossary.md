# Glossary

| Term | Meaning |
|---|---|
| **Admin** | The single farm owner/manager account. Sees all vendors and all data. |
| **Vendor** | A client who receives milk from the farm and logs each delivery. |
| **Vendor status** | One of `pending` (signed up, awaiting approval), `active`, `rejected`, `deactivated`. Only `active` vendors can log. |
| **Entry** | One logged delivery: vendor, business date, slot, liters, photo, GPS, timestamps. |
| **Slot** | Which delivery of the day an entry is for: `morning`, `evening`, `extra1`, `extra2`. One entry per slot per vendor per day. |
| **Business date** | The calendar date in IST (Asia/Kolkata) at which the photo was captured. |
| **Month** | Calendar month in IST. "Current month" is the IST month at the server's current time. |
| **Month total** | Sum of liters of all non-voided entries of a vendor in a month. |
| **Flag** | A marker on an entry that the admin should look at: `edited`, `admin_entered`, `gps_unavailable`, `time_mismatch`, `late_sync`, `sync_conflict`. |
| **Edit flag** | An open `edited` flag that the admin has not yet marked as reviewed. |
| **Revision** | An immutable record of one change to an entry: before values, after values, who, when, why. |
| **Void** | Admin action that cancels an entry (with reason). Voided entries do not count in totals. |
| **Missed slot** | A Morning or Evening slot of an active vendor that has no entry by the missed cutoff time. |
| **Rate** | Price per liter (INR) set by the admin for a vendor, with an effective-from date. |
| **Pending sync** | An entry saved on the phone but not yet uploaded. |
| **Stamp** | Text burned into the photo image: date, time, slot, vendor name. |
