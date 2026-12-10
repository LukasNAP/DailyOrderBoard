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
| `docs/` | Target architecture, the board's logic, irest integration notes, and open questions. |
| `data/` | Local copies of the board's data files. **Never committed**: they hold company data. |

## Running the engine check

```
python3 engine/validate.py data/rows.json
```

`data/rows.json` is the board's published `rows.json`, copied in by hand.

## Status

- Reorder engine rebuilt: everything downstream of the reorder point matches
  the board on 99% or more of rows. Reorder points for non-Smooth patterns are
  not reproduced yet.
- Database designed (`sql/`). The `staging` tables wait on mapping the DWStage inputs.
- Waiting on Stewart: the nightly job's code and queries.
- Waiting on Lynn: an irest key for the board, minimum order quantity and order
  multiple fields, line due dates, single-line cancel, and volume.

This repository is temporary. It moves to Azure DevOps once the project and
pipelines are set up there.
