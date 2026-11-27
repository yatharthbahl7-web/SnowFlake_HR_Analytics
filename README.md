# Snowflake HR Analytics

This project loads synthetic employee CSV batches from Azure Blob Storage into Snowflake. Silver keeps the latest employee record using Slowly Changing Dimension (SCD) Type 1. Gold keeps effective-dated versions using SCD Type 2.

## Pipeline architecture

```mermaid
flowchart TD
    Azure["Azure Blob Storage · employees/*.csv"] --> Stage["External stage · HR_EXTERNAL_STAGE"]
    Stage -->|COPY INTO| Bronze["Bronze · EMPLOYEE_STG"]
    Bronze --> Clean["Silver · VW_EMPLOYEE_CLEAN<br/>Validate, cast, and deduplicate"]
    Clean -->|Type 1 MERGE| Silver["Silver · EMPLOYEE_SILVER<br/>Latest row per employee"]
    Silver --> Stream["Standard stream · EMPLOYEE_STREAM"]
    Stream -->|Transactional PROCESS_SCD2| Gold["Gold · DIM_EMPLOYEE<br/>Current and historical versions"]

    Load["TASK_LOAD_BRONZE"] -.-> Bronze
    Process["TASK_PROCESS_SILVER"] -.-> Silver
    History["TASK_PROCESS_GOLD"] -.-> Gold
    Load -->|AFTER| Process
    Process -->|AFTER · stream has data| History
```

Bronze retains the source filename and scan timestamp. Silver chooses the latest valid row per employee and updates it when a tracked attribute changes. Gold closes the previous version at the incoming effective date and inserts the new current version. Current rows have a null end date. Termination arrives as a status update, so the terminated employee still has a current Gold version.

## Set up and run

1. Use a fresh Snowflake sandbox, a warehouse named `COMPUTE_WH` (or update the task script), and an Azure Blob container with an `employees/` prefix. Use a Snowflake setup role with the required database, schema, object creation, and integration privileges. The common task owner needs warehouse usage, the account-level `EXECUTE TASK` privilege, and access to the pipeline objects.
2. In [SCD1-Implementation.sql](sql/SCD1-Implementation.sql), replace `<azure-tenant-id>`, `<storage-account>`, and `<container>` in your Snowflake copy. Select your warehouse and run through `DESC STORAGE INTEGRATION`. Complete the Azure consent flow and grant the Snowflake service principal **Storage Blob Data Reader** on the intended container, then run the remaining SQL. The script creates the stage, tables, stream, and cleaning view. Run this setup once in a fresh environment, since it includes object creation and replacement statements. [Snowflake Azure setup guide](https://docs.snowflake.com/en/user-guide/data-load-azure-config)
3. Run [SCD2-Implementation.sql](sql/SCD2-Implementation.sql) to define the Gold procedure, then [SCD_Tasks.sql](sql/SCD_Tasks.sql) to create the task graph and resume its two child tasks. Leave the root suspended for the batch-by-batch demo. [Snowflake task graph guide](https://docs.snowflake.com/en/user-guide/tasks-graphs)
4. Upload the CSVs from [data/](data/) in the order below. Upload one file, trigger the graph, and verify the result before adding the next file. The root task scans the entire stage prefix, and Silver selects the latest eligible row per employee. Loading the batches together can collapse intermediate versions.

```sql
EXECUTE TASK EMPLOYEE_DB.ORCHESTRATION.TASK_LOAD_BRONZE AWAIT;
```

For a manual first-batch walkthrough, upload only the first CSV and run [Manual_First_Batch.sql](sql/Manual_First_Batch.sql) after creating the Gold procedure, while the task graph is idle. It runs the Bronze copy, quality checks, Silver merge, and Gold procedure directly. After the demo, resume the root task only if you want the two-minute warehouse-backed schedule.

## Verify the demo

Run [Verify.sql](sql/Verify.sql) after each batch. Check task history for task failures and compare the counts to the expected results for a fresh run.

| File | Bronze rows | Silver employees | Gold versions |
| --- | ---: | ---: | ---: |
| `employees_20261125.csv` | 30 | 30 | 30 |
| `employees_20261126.csv` | 38 | 32 | 37 |
| `employees_20261127.csv` | 46 | 34 | 43 |

After the final batch, expect an empty stream, 34 current Gold versions and 9 expired versions. Employee `1001` should have three versions, and employee `1007` should have a current version with status `TERMINATED`. See the [sample data notes](data/README.md) for batch details.
