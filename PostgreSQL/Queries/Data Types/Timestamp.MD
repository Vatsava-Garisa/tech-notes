
# Common Date/Time Data Types in SQL

* **Type**: `date`
**Example**: 2025-08-09
**Description / Use Case**: Just the date; e.g., DOB.

* **Type**: `time`
**Example**: 14:30:00
**Description / Use Case**: Time of day only.

* **Type**: `timestamp`
**Example**: 2025-08-09 14:30:00
**Description / Use Case**: Date + time (no timezone).

* **Type**: `timestamptz`
**Example**: 2025-08-09 14:30:00+05:30
**Description / Use Case**: Date + time with timezone; good for global apps.

* **Type**: `interval`
**Example**: 2 days 3 hours
**Description / Use Case**: Represents a duration.


💡 Tip: Always prefer timestamptz for apps that work across time zones.
