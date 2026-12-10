# Target architecture

## Principles

- **Reads come from DWStage.** It is the operational data store (estate rule,
  November 17, 2026).
- **Writes to A+ go only through irest**, which drives the A+ screens so every
  A+ validation runs. Nothing writes to A+ by SQL.
- **The buyer is named on every write** (`X-User-Id`), and every write is
  logged on our side, because A+ still attributes purchase orders to the bot.
- **Small and cheap.** About 1,100 item and warehouse rows per buyer. No
  Synapse, Fabric, Databricks or Kubernetes.

## Components

| Component | Azure service | Job |
|---|---|---|
| Nightly copy | Data Factory | Copy sales lines, on hand, allocated, backorders, open purchase order lines, receipt history and the item master from DWStage. |
| Database | Azure SQL Database (serverless) | Snapshots, calculated results, buyer input, the write log and settings. |
| Reorder engine | Container Apps job | Runs after the copy: pattern, reorder point, stop-buying level, order size, status, flags. |
| Web app | Container Apps | The board. Entra ID sign-in; buyers see their own buyer code, managers see all. |
| Write queue | Service Bus | Approved purchase order creates and approvals, sent to irest at a controlled pace. |
| Write worker | Container Apps | Takes one message at a time and calls irest with the board's key, `Idempotency-Key`, `X-Preflight` first, and `X-User-Id`. |
| Vendor emails | Microsoft Graph | Drafts vendor check emails in the buyer's own Outlook. Never sends. |
| Secrets | Key Vault and managed identities | No stored passwords. The irest key lives here. |
| Monitoring | Azure Monitor | Alert when the nightly run fails or the data date is not today. |

Networking: private endpoints for the database and Key Vault, the Container
Apps environment on a private virtual network, and the existing connection to
on premises. irest stays on premises and internal only.

Delivery: Bicep templates and Azure DevOps pipelines, with separate development
and production resource groups.

## Database schemas

| Schema | Holds |
|---|---|
| `staging` | Raw nightly copies from DWStage. |
| `calc` | Reorder points, statuses, flags, open order flags, each stamped with the engine version. |
| `app` | Buyer feedback, flag answers, customer rules, order multiples, vendor check settings. |
| `queue` | Purchase order creates and approvals sent to irest, with the purchase order number irest returns; cancel requests and proposed A+ updates for a person to act on. |
| `config` | Service levels, review periods, stop-buying days per pattern. |

## What irest can do for the board today

| Board action | irest endpoint | Ready? |
|---|---|---|
| Create a purchase order | `POST /api/v1/purchase-orders` | Yes. Rehearsal supported. Drop-ship refused. No line due date. |
| Approve it | `POST .../approval` | Yes |
| Change an open line's quantity | `PATCH /api/v1/purchase-orders/{company}/{pono}` | Quantity only |
| Cancel a stale line | none | No |
| Set minimum order quantity or order multiple | none | No: not in the item warehouse change |

Before changing an existing line, read it fresh through irest, never from last
night's copy, to avoid overwriting someone else's change.
