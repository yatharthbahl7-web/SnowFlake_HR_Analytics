# Synthetic HR source data

Three deterministic CSV batches for a Snowflake Streams, Tasks and SCD pipeline. All records are fictional. Upload one batch at a time and process it before uploading the next. Day 1 is an initial snapshot; days 2 and 3 are incremental upsert batches, not full snapshots. Missing employees are not deletions. Termination is represented by employment_status = TERMINATED, not a physical delete.

Match on employee_id. Compare descriptive attributes and employment_status, not effective_date alone. effective_date is the source effective date; hire_date is the original hiring date. All salaries are annual USD amounts.

| Batch | Source rows | New | Changed | Unchanged | Silver rows | Gold versions |
|---|---:|---:|---:|---:|---:|---:|
| 2026-11-25 | 30 | 30 | 0 | 0 | 30 | 30 |
| 2026-11-26 | 8 | 2 | 5 | 1 | 32 | 37 |
| 2026-11-27 | 8 | 2 | 4 | 2 | 34 | 43 |

Expected final: 34 current dimension versions (33 active employees, 1 terminated employee), 9 expired versions, 43 total versions. This assumes all descriptive changes are tracked and unchanged rows do not trigger updates.

Employee 1001 has three versions: initial, promotion/pay raise, relocation. Employee 1007 is terminated in batch 3.
