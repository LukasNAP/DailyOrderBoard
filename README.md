# Daily Order Board

Moving Stewart Whitmire's Daily Order Board prototype onto Atlantic Packaging's
Azure platform, with purchase orders created in A+ through irest.

The prototype is a claude.ai artifact (buyer LLS). It shows each buyer what to
order today, what to watch and what to hold, and collects the buyer's answers.
Its numbers come from a nightly job that is not in the artifact.

| Folder | What is in it |
|---|---|
| `engine/` | The reorder engine rebuilt in Python from the board's published output, with a script that checks it row by row. See `engine/README.md` for what matches and what is still open. |
| `sql/` | Azure SQL Database scripts: settings, nightly results, buyer input and the write queue. Run in number order. Not yet run against a real database. |
| `docs/` | Target architecture, the reorder formula as Stewart documented it, irest integration notes, and open questions. |
| `data/` | Local copies of the board's data files. **Never committed**: they hold company data. |

## Database

Tables are named schema\_table: `config` holds the settings purchasing can
change, `calc` the nightly results (every row tied to a run), `app` what
buyers enter, and `queue` the work going to A+, through irest or by hand.
The full definitions are in [`sql/`](sql/).

```mermaid
erDiagram
    config_PatternRule ||--o{ calc_ItemSuggestion : "rules for"
    config_PatternRule ||--o{ app_PatternOverride : "chosen as"
    calc_Run ||--o{ calc_ItemSuggestion : produces
    calc_Run ||--o{ calc_OpenOrderLine : produces
    calc_Run ||--o{ calc_DemandFlag : produces
    calc_Run ||--o{ calc_ProposedAplusUpdate : produces
    calc_ItemSuggestion ||--o| app_SuggestionAction : "buyer acts on"
    calc_DemandFlag ||--o| app_FlagAnswer : "buyer answers"
    calc_ProposedAplusUpdate ||--o| app_AplusUpdateDecision : "buyer decides"
    app_SuggestionAction ||--o{ queue_PurchaseOrderRequestLine : "becomes"
    queue_PurchaseOrderRequest ||--|{ queue_PurchaseOrderRequestLine : contains
    queue_PurchaseOrderRequest ||--o{ queue_IrestCall : "sent to irest"
    app_AplusUpdateDecision ||--o| queue_ManualTask : "set in A+ by hand"
    calc_OpenOrderLine ||--o| queue_ManualTask : "cancel by hand"

    config_PatternRule {
        varchar PatternClass PK
        tinyint ReviewWeeks
        decimal PlaybookStopDays
        decimal ServiceLevel
        decimal FixedOrderWeeks
    }
    calc_Run {
        int RunId PK
        date DataDate
        varchar EngineVersion
        varchar Status
    }
    calc_ItemSuggestion {
        int RunId PK,FK
        varchar ItemNumber PK
        varchar Warehouse PK
        varchar BuyerCode
        varchar Status
        bit Urgent
        decimal ReorderPoint
        decimal SuggestedQty
    }
    calc_OpenOrderLine {
        int RunId PK,FK
        varchar PoNumber PK
        varchar LineNumber PK
        date DueDate
        decimal QtyOpen
        varchar Flags
    }
    calc_DemandFlag {
        int RunId PK,FK
        varchar FlagId PK
        varchar Kinds
        decimal Quantity
    }
    calc_ProposedAplusUpdate {
        int RunId PK,FK
        varchar ItemNumber PK
        varchar AplusField PK
        decimal ProposedValue
    }
    app_SuggestionAction {
        bigint ActionId PK
        date BoardDate
        varchar Action
        decimal Quantity
        nvarchar EnteredBy
    }
    app_FlagAnswer {
        varchar FlagId PK
        varchar Answer
    }
    app_AplusUpdateDecision {
        varchar ItemNumber PK
        varchar AplusField PK
        varchar Decision
    }
    app_PatternOverride {
        varchar ItemNumber PK
        varchar Warehouse PK
        varchar PatternClass FK
    }
    queue_PurchaseOrderRequest {
        bigint RequestId PK
        uniqueidentifier IdempotencyKey
        varchar State
        varchar PoNumber
        varchar AplusUserId
    }
    queue_PurchaseOrderRequestLine {
        bigint RequestId PK,FK
        smallint LineSeq PK
        bigint ActionId FK
        decimal Quantity
    }
    queue_IrestCall {
        bigint CallId PK
        bigint RequestId FK
        smallint Status
    }
    queue_ManualTask {
        bigint TaskId PK
        varchar Kind
        datetime2 DoneAt
    }
```

Not shown: `config.Setting`, `config.PatternRuleHistory`, `app.CustomerRule`,
`app.OrderMultiple`, `app.VendorCheckSetting`, `app.VendorCheck` and
`app.OrderLineCheckSetting`, which stand alone or link by item, vendor or
purchase order number.

## Running the engine check

```
python3 engine/validate.py data/rows.json
```

`data/rows.json` is the board's published `rows.json`, copied in by hand.

## Status

- Reorder engine rebuilt: everything downstream of the reorder point matches
  the board on 99% or more of rows. Non-Smooth reorder points are simulated;
  the method is written from Stewart's deck but not yet validated.
- Database designed (`sql/`). DWStage inputs mapped and confirmed against the board: current stock, open orders, and the demand and lead time inputs, which reproduce Stewart's deck exactly (`docs/dwstage-mapping.md`, `engine/inputs.py`).
- Waiting on Stewart: the nightly job's code and queries (on his laptop).
- Waiting on Lynn: an irest key for the board, minimum order quantity and order
  multiple fields, line due dates, single-line cancel, and volume.

This repository is temporary. It moves to Azure DevOps once the project and
pipelines are set up there.
